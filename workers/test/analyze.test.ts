import { describe, expect, it, beforeEach, afterEach, vi } from 'vitest'
import app from '../src/index'
import { mintAppJWT } from '../src/jwt'
import { GEMINI_STREAM_URL } from '../src/gemini'
import { makeFakeD1, makeFakeKV, type FakeD1 } from './helpers/fakes'

const JWT_SECRET = 'unit-test-secret'
const APPLE_BUNDLE_ID = 'com.example.golf-coach'
const APPLE_TEAM_ID = 'AAAA111111'

const VALID_ANALYSIS = {
  overall_grade: 'B+',
  club: '7-iron',
  summary: 'Athletic setup. Lead wrist cups at the top.',
  phases: [
    { phase: 'Address', grade: 'A-', note: 'Balanced setup, neutral grip', key_frame_ms: 0 },
    { phase: 'Takeaway', grade: 'B+', note: 'Hands stay connected to chest', key_frame_ms: 300 },
    { phase: 'Top', grade: 'C', note: 'Lead wrist cups, face opens', key_frame_ms: 800 },
    { phase: 'Down', grade: 'B', note: 'Hips lead, hands shallow', key_frame_ms: 1100 },
    { phase: 'Impact', grade: 'B-', note: 'Shaft lean OK, face slightly open', key_frame_ms: 1300 },
    { phase: 'Finish', grade: 'A-', note: 'Balanced finish to lead side', key_frame_ms: 1900 },
  ],
  top_priority: { phase: 'Top', fault: 'Cupped lead wrist opens face', drill: 'Door-frame drill at top' },
}

function makeEnv(d1: D1Database = makeFakeD1(), kv: KVNamespace = makeFakeKV()) {
  return {
    AUTH_DB: d1,
    RATE_LIMITS: kv,
    GEMINI_API_KEY: 'fake-key',
    JWT_SECRET,
    APPLE_BUNDLE_ID,
    APPLE_TEAM_ID,
    ENVIRONMENT: 'test',
  }
}

function geminiSSEBody(chunks: Array<{ text?: string; finishReason?: string }>): string {
  return chunks
    .map((chunk) => {
      const candidate: Record<string, unknown> = {}
      if (chunk.text !== undefined) candidate.content = { parts: [{ text: chunk.text }] }
      if (chunk.finishReason !== undefined) candidate.finishReason = chunk.finishReason
      return `data: ${JSON.stringify({ candidates: [candidate] })}\n\n`
    })
    .join('')
}

function mockGeminiStream(body: string, status = 200) {
  return vi.fn(async (input: RequestInfo | URL) => {
    const url = typeof input === 'string' ? input : input instanceof URL ? input.toString() : input.url
    if (url.startsWith(GEMINI_STREAM_URL)) {
      return new Response(body, { status, headers: { 'content-type': 'text/event-stream' } })
    }
    throw new Error(`unexpected fetch in test: ${url}`)
  }) as typeof fetch
}

async function parseSSE(res: Response): Promise<Array<{ event: string; data: unknown }>> {
  const text = await res.text()
  const events: Array<{ event: string; data: unknown }> = []
  let currentEvent = ''
  for (const line of text.split('\n')) {
    if (line.startsWith('event:')) currentEvent = line.slice(6).trim()
    else if (line.startsWith('data:')) {
      const payload = line.slice(5).trim()
      try {
        events.push({ event: currentEvent || 'message', data: JSON.parse(payload) })
      } catch {
        events.push({ event: currentEvent || 'message', data: payload })
      }
    }
  }
  return events
}

let originalFetch: typeof globalThis.fetch
let validJWT: string

beforeEach(async () => {
  originalFetch = globalThis.fetch
  validJWT = await mintAppJWT({ uid: 'u-test' }, JWT_SECRET)
})

afterEach(() => {
  globalThis.fetch = originalFetch
})

function makeFormData(opts: { video?: Blob | null; pose?: string | null; club?: string }): FormData {
  const fd = new FormData()
  if (opts.video !== null) {
    fd.append(
      'video',
      opts.video ?? new Blob([new Uint8Array([0x00, 0x00, 0x00, 0x18])], { type: 'video/mp4' }),
      'swing.mp4'
    )
  }
  if (opts.pose !== null) fd.append('pose_metrics', opts.pose ?? '{"tempoMs":1600}')
  if (opts.club !== undefined) fd.append('club', opts.club)
  return fd
}

describe('POST /v1/analyze — auth', () => {
  it('401s without a bearer header', async () => {
    const res = await app.request(
      '/v1/analyze',
      { method: 'POST', body: makeFormData({}) },
      makeEnv()
    )
    expect(res.status).toBe(401)
  })

  it('401s with a token signed by the wrong secret', async () => {
    const bad = await mintAppJWT({ uid: 'u-1' }, 'wrong-secret')
    const res = await app.request(
      '/v1/analyze',
      {
        method: 'POST',
        headers: { Authorization: `Bearer ${bad}` },
        body: makeFormData({}),
      },
      makeEnv()
    )
    expect(res.status).toBe(401)
  })
})

describe('POST /v1/analyze — input validation', () => {
  it('400s when video is missing', async () => {
    globalThis.fetch = mockGeminiStream('')
    const res = await app.request(
      '/v1/analyze',
      {
        method: 'POST',
        headers: { Authorization: `Bearer ${validJWT}` },
        body: makeFormData({ video: null }),
      },
      makeEnv()
    )
    expect(res.status).toBe(400)
    expect(((await res.json()) as { error: string }).error).toBe('video_required')
  })

  it('400s when pose_metrics is missing', async () => {
    globalThis.fetch = mockGeminiStream('')
    const res = await app.request(
      '/v1/analyze',
      {
        method: 'POST',
        headers: { Authorization: `Bearer ${validJWT}` },
        body: makeFormData({ pose: null }),
      },
      makeEnv()
    )
    expect(res.status).toBe(400)
    expect(((await res.json()) as { error: string }).error).toBe('pose_metrics_required')
  })

  it('400s when pose_metrics is not valid JSON', async () => {
    globalThis.fetch = mockGeminiStream('')
    const res = await app.request(
      '/v1/analyze',
      {
        method: 'POST',
        headers: { Authorization: `Bearer ${validJWT}` },
        body: makeFormData({ pose: 'not-json' }),
      },
      makeEnv()
    )
    expect(res.status).toBe(400)
    expect(((await res.json()) as { error: string }).error).toBe('pose_metrics_invalid_json')
  })
})

describe('POST /v1/analyze — happy path', () => {
  it('forwards Gemini deltas as log events and emits a final result', async () => {
    const json = JSON.stringify(VALID_ANALYSIS)
    const mid = Math.floor(json.length / 2)
    const body = geminiSSEBody([
      { text: json.slice(0, mid) },
      { text: json.slice(mid) },
      { finishReason: 'STOP' },
    ])
    globalThis.fetch = mockGeminiStream(body)
    const d1 = makeFakeD1() as FakeD1
    const res = await app.request(
      '/v1/analyze',
      {
        method: 'POST',
        headers: { Authorization: `Bearer ${validJWT}` },
        body: makeFormData({ club: '7-iron' }),
      },
      makeEnv(d1)
    )
    expect(res.status).toBe(200)
    const events = await parseSSE(res)
    const stages = events.filter((e) => e.event === 'stage').map((e) => (e.data as { stage: string }).stage)
    expect(stages).toContain('preparing')
    expect(stages).toContain('calling_gemini')
    expect(stages).toContain('streaming')
    expect(stages).toContain('finalizing')

    const logs = events.filter((e) => e.event === 'log')
    expect(logs.length).toBeGreaterThan(0)

    const result = events.find((e) => e.event === 'result')
    expect(result).toBeDefined()
    expect((result?.data as { overall_grade: string }).overall_grade).toBe('B+')

    expect(d1._sessions.size).toBe(1)
  })

  it('recovers when the model wraps the JSON in prose', async () => {
    const wrapped = 'Here you go: ' + JSON.stringify(VALID_ANALYSIS) + '\nThanks!'
    const body = geminiSSEBody([{ text: wrapped }, { finishReason: 'STOP' }])
    globalThis.fetch = mockGeminiStream(body)
    const res = await app.request(
      '/v1/analyze',
      {
        method: 'POST',
        headers: { Authorization: `Bearer ${validJWT}` },
        body: makeFormData({}),
      },
      makeEnv()
    )
    const events = await parseSSE(res)
    const result = events.find((e) => e.event === 'result')
    expect(result).toBeDefined()
    expect((result?.data as { overall_grade: string }).overall_grade).toBe('B+')
  })
})

describe('POST /v1/analyze — error paths', () => {
  it('emits a user-friendly error on MAX_TOKENS finish', async () => {
    const body = geminiSSEBody([{ text: '{"partial"' }, { finishReason: 'MAX_TOKENS' }])
    globalThis.fetch = mockGeminiStream(body)
    const res = await app.request(
      '/v1/analyze',
      {
        method: 'POST',
        headers: { Authorization: `Bearer ${validJWT}` },
        body: makeFormData({}),
      },
      makeEnv()
    )
    const events = await parseSSE(res)
    const err = events.find((e) => e.event === 'error')
    expect(err).toBeDefined()
    expect((err?.data as { message: string }).message).toMatch(/cut off/i)
  })

  it('emits an error when Gemini returns non-2xx', async () => {
    globalThis.fetch = mockGeminiStream('upstream boom', 500)
    const res = await app.request(
      '/v1/analyze',
      {
        method: 'POST',
        headers: { Authorization: `Bearer ${validJWT}` },
        body: makeFormData({}),
      },
      makeEnv()
    )
    const events = await parseSSE(res)
    const err = events.find((e) => e.event === 'error')
    expect(err).toBeDefined()
    expect((err?.data as { message: string }).message).toMatch(/gemini_status_500/)
  })

  it('emits an error when the stream ends without a finishReason', async () => {
    const body = geminiSSEBody([{ text: '{"hello"' }])
    globalThis.fetch = mockGeminiStream(body)
    const res = await app.request(
      '/v1/analyze',
      {
        method: 'POST',
        headers: { Authorization: `Bearer ${validJWT}` },
        body: makeFormData({}),
      },
      makeEnv()
    )
    const events = await parseSSE(res)
    const err = events.find((e) => e.event === 'error')
    expect(err).toBeDefined()
    expect((err?.data as { message: string }).message).toMatch(/dropped/i)
  })
})

describe('POST /v1/analyze — rate limiting', () => {
  it('returns 429 once the daily counter exceeds 20', async () => {
    const kv = makeFakeKV()
    const today = new Date().toISOString().slice(0, 10)
    await kv.put(`rate:u-test:${today}`, '20')
    const res = await app.request(
      '/v1/analyze',
      {
        method: 'POST',
        headers: { Authorization: `Bearer ${validJWT}` },
        body: makeFormData({}),
      },
      makeEnv(undefined, kv)
    )
    expect(res.status).toBe(429)
    const body = (await res.json()) as { error: string }
    expect(body.error).toBe('rate_limited')
  })
})
