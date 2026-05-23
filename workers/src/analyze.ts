import { Hono } from 'hono'
import { streamSSE } from 'hono/streaming'
import type { Env } from './env'
import { verifyAppJWT, type AppClaims } from './jwt'
import { checkAndIncrementRateLimit } from './ratelimit'
import {
  GEMINI_STREAM_URL,
  buildGeminiRequestBody,
  encodeBase64,
  parseGeminiSSELine,
  extractEmbeddedJSON,
  userMessageForFinishReason,
} from './gemini'

type Variables = { user: AppClaims }

export const analyze = new Hono<{ Bindings: Env; Variables: Variables }>()

analyze.use('/v1/analyze', async (c, next) => {
  const header = c.req.header('Authorization')
  if (!header?.startsWith('Bearer ')) {
    return c.json({ error: 'missing_bearer' }, 401)
  }
  try {
    const claims = await verifyAppJWT(header.slice(7), c.env.JWT_SECRET)
    c.set('user', claims)
  } catch (err) {
    console.error('app_jwt_invalid:', (err as Error).message)
    return c.json({ error: 'invalid_token' }, 401)
  }
  await next()
})

analyze.post('/v1/analyze', async (c) => {
  const user = c.get('user')

  let body: Record<string, string | File | (string | File)[]>
  try {
    body = await c.req.parseBody()
  } catch {
    return c.json({ error: 'invalid_multipart' }, 400)
  }

  const video = body['video']
  if (!video || !(video instanceof File)) {
    return c.json({ error: 'video_required' }, 400)
  }
  const poseMetricsRaw = body['pose_metrics']
  if (typeof poseMetricsRaw !== 'string') {
    return c.json({ error: 'pose_metrics_required' }, 400)
  }
  try {
    JSON.parse(poseMetricsRaw)
  } catch {
    return c.json({ error: 'pose_metrics_invalid_json' }, 400)
  }
  const club = typeof body['club'] === 'string' ? body['club'] : 'unknown'

  const rate = await checkAndIncrementRateLimit(c.env.RATE_LIMITS, user.uid)
  if (!rate.allowed) {
    return c.json({ error: 'rate_limited', usedToday: rate.usedToday }, 429)
  }

  return streamSSE(c, async (stream) => {
    const send = (event: string, data: unknown) =>
      stream.writeSSE({ event, data: JSON.stringify(data) })

    try {
      await send('stage', { stage: 'preparing', progress: 0.1 })

      const videoBytes = new Uint8Array(await video.arrayBuffer())
      const videoBase64 = encodeBase64(videoBytes)

      await send('stage', { stage: 'calling_gemini', progress: 0.3 })

      const geminiResponse = await fetch(GEMINI_STREAM_URL, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'x-goog-api-key': c.env.GEMINI_API_KEY,
        },
        body: JSON.stringify(
          buildGeminiRequestBody({ videoBase64, club, poseMetricsJson: poseMetricsRaw })
        ),
      })

      if (!geminiResponse.ok || !geminiResponse.body) {
        const errBody = await geminiResponse.text().catch(() => '')
        console.error('gemini_http_error:', geminiResponse.status, errBody.slice(0, 200))
        await send('error', { message: `gemini_status_${geminiResponse.status}` })
        return
      }

      const reader = geminiResponse.body.getReader()
      const decoder = new TextDecoder()
      let buf = ''
      let jsonBuf = ''
      let didFinish = false
      let firstDeltaSeen = false
      let chunkCount = 0
      let lineCount = 0
      let lastFinishReason: string | undefined

      while (true) {
        const { done, value } = await reader.read()
        if (done) break
        chunkCount++
        buf += decoder.decode(value, { stream: true })
        const lines = buf.split('\n')
        buf = lines.pop() ?? ''
        for (const rawLine of lines) {
          const evt = parseGeminiSSELine(rawLine)
          if (!evt) continue
          lineCount++
          if (evt.finishReason) lastFinishReason = evt.finishReason
          if (evt.text) {
            if (!firstDeltaSeen) {
              firstDeltaSeen = true
              await send('stage', { stage: 'streaming', progress: 0.55 })
            }
            jsonBuf += evt.text
            await send('log', { text: evt.text })
          }
          if (evt.isDone) {
            didFinish = true
            break
          }
        }
        if (didFinish) break
      }
      await send('stage', { stage: 'finalizing', progress: 0.95 })
      console.log(`gemini_stream chunks=${chunkCount} lines=${lineCount} jsonLen=${jsonBuf.length} finishReason=${lastFinishReason ?? 'none'} bufRemaining=${buf.length}`)

      if (!didFinish) {
        await send('error', { message: 'Connection to the model dropped mid-analysis. Try again.' })
        return
      }
      if (lastFinishReason && lastFinishReason !== 'STOP') {
        await send('error', { message: userMessageForFinishReason(lastFinishReason) })
        return
      }
      if (!jsonBuf.trim().length) {
        await send('error', { message: 'Model returned an empty response. Try another clip.' })
        return
      }

      let analysis: unknown
      try {
        analysis = JSON.parse(jsonBuf)
      } catch (firstErr) {
        const slice = extractEmbeddedJSON(jsonBuf)
        if (slice) {
          try {
            analysis = JSON.parse(slice)
          } catch (secondErr) {
            console.error(
              'analysis_parse_failed (both):',
              (firstErr as Error).message,
              (secondErr as Error).message,
              jsonBuf.slice(0, 400)
            )
            await send('error', { message: 'Could not parse the model’s response. Try again.' })
            return
          }
        } else {
          console.error('analysis_parse_failed (no-braces):', (firstErr as Error).message, jsonBuf.slice(0, 400))
          await send('error', { message: 'Could not parse the model’s response. Try again.' })
          return
        }
      }

      try {
        await c.env.AUTH_DB.prepare(
          'INSERT INTO sessions (id, user_id, club, pose_metrics_json, analysis_json) VALUES (?, ?, ?, ?, ?)'
        )
          .bind(crypto.randomUUID(), user.uid, club, poseMetricsRaw, JSON.stringify(analysis))
          .run()
      } catch (err) {
        console.error('session_persist_failed:', (err as Error).message)
      }

      await send('result', analysis)
    } catch (err) {
      console.error('analyze_unhandled:', (err as Error).message)
      await send('error', { message: 'internal_error' })
    }
  })
})
