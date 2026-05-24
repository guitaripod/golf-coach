import { existsSync, readFileSync } from 'node:fs'
import { homedir } from 'node:os'
import { dirname, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const apiKey = readFileSync(resolve(homedir(), '.gemini-api-key'), 'utf8').trim()
const here = dirname(fileURLToPath(import.meta.url))
const videoPath = process.argv[2] ?? resolve(here, '../../golf-coachTests/Fixtures/swing.mp4')
if (!existsSync(videoPath)) {
  console.error(`No video at ${videoPath}.`)
  console.error('Drop your own swing clip there, or pass an explicit path: node test-gemini-direct.mjs /path/to/swing.mp4')
  process.exit(1)
}
const videoBytes = new Uint8Array(readFileSync(videoPath))
const videoBase64 = Buffer.from(videoBytes).toString('base64')

const body = {
  systemInstruction: {
    parts: [
      {
        text: 'You are an expert golf-swing biomechanics analyst. Phases in order: Address, Takeaway, Top, Down, Impact, Finish. Be honest. Twelve-word notes max per phase.',
      },
    ],
  },
  contents: [
    {
      role: 'user',
      parts: [
        { text: 'Analyze this golf swing. Club: 7 iron.' },
        { inlineData: { mimeType: 'video/mp4', data: videoBase64 } },
      ],
    },
  ],
  generationConfig: {
    temperature: 0.2,
    responseMimeType: 'application/json',
    maxOutputTokens: 2048,
    responseSchema: {
      type: 'object',
      properties: {
        overall_grade: {
          type: 'string',
          enum: ['A+', 'A', 'A-', 'B+', 'B', 'B-', 'C+', 'C', 'C-', 'D', 'F'],
        },
        club: { type: 'string' },
        summary: { type: 'string' },
        phases: {
          type: 'array',
          minItems: 6,
          maxItems: 6,
          items: {
            type: 'object',
            properties: {
              phase: {
                type: 'string',
                enum: ['Address', 'Takeaway', 'Top', 'Down', 'Impact', 'Finish'],
              },
              grade: {
                type: 'string',
                enum: ['A+', 'A', 'A-', 'B+', 'B', 'B-', 'C+', 'C', 'C-', 'D', 'F'],
              },
              note: { type: 'string' },
              key_frame_ms: { type: 'integer' },
            },
            required: ['phase', 'grade', 'note', 'key_frame_ms'],
          },
        },
        top_priority: {
          type: 'object',
          properties: {
            phase: {
              type: 'string',
              enum: ['Address', 'Takeaway', 'Top', 'Down', 'Impact', 'Finish'],
            },
            fault: { type: 'string' },
            drill: { type: 'string' },
          },
          required: ['phase', 'fault', 'drill'],
        },
      },
      required: ['overall_grade', 'club', 'summary', 'phases', 'top_priority'],
    },
  },
}

const url =
  'https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash:streamGenerateContent?alt=sse'

console.error('uploading', videoBytes.byteLength, 'bytes...')
const t0 = Date.now()
const resp = await fetch(url, {
  method: 'POST',
  headers: { 'Content-Type': 'application/json', 'x-goog-api-key': apiKey },
  body: JSON.stringify(body),
})
console.error('headers:', resp.status, resp.statusText, 'after', Date.now() - t0, 'ms')
console.error('content-type:', resp.headers.get('content-type'))

if (!resp.ok || !resp.body) {
  console.error('body:', await resp.text())
  process.exit(1)
}

const reader = resp.body.getReader()
const decoder = new TextDecoder()
let buf = ''
let lineCount = 0
let textLen = 0
let lastFinishReason = null

while (true) {
  const { done, value } = await reader.read()
  if (done) break
  buf += decoder.decode(value, { stream: true })
  const lines = buf.split('\n')
  buf = lines.pop() ?? ''
  for (const raw of lines) {
    const line = raw.replace(/\r$/, '')
    if (!line.startsWith('data: ')) {
      if (line.trim().length > 0) console.error('non-data line:', JSON.stringify(line.slice(0, 80)))
      continue
    }
    lineCount++
    const payload = line.slice(6).trim()
    if (!payload) continue
    try {
      const evt = JSON.parse(payload)
      const cand = evt.candidates?.[0]
      const text = cand?.content?.parts?.[0]?.text ?? ''
      const fr = cand?.finishReason
      if (fr) lastFinishReason = fr
      textLen += text.length
      console.error(
        `[${lineCount}] textLen=${text.length} totalText=${textLen} fr=${fr ?? '-'} usage=${JSON.stringify(evt.usageMetadata ?? {})}`
      )
    } catch (e) {
      console.error('parse fail:', e.message, payload.slice(0, 120))
    }
  }
}

console.error('---')
console.error('done. lines=', lineCount, 'textLen=', textLen, 'finishReason=', lastFinishReason)
console.error('elapsed:', ((Date.now() - t0) / 1000).toFixed(1), 's')
console.error('remaining buf:', JSON.stringify(buf.slice(0, 80)))
