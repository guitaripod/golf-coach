import { describe, expect, it } from 'vitest'
import {
  GEMINI_MODEL,
  GEMINI_STREAM_URL,
  SWING_ANALYSIS_SCHEMA,
  buildGeminiRequestBody,
  buildUserPrompt,
  encodeBase64,
  extractEmbeddedJSON,
  parseGeminiSSELine,
  userMessageForFinishReason,
} from '../src/gemini'

describe('gemini constants', () => {
  it('uses gemini-3.5-flash with SSE streaming', () => {
    expect(GEMINI_MODEL).toBe('gemini-3.5-flash')
    expect(GEMINI_STREAM_URL).toContain(':streamGenerateContent?alt=sse')
  })

  it('schema requires all top-level fields', () => {
    expect(SWING_ANALYSIS_SCHEMA.required).toEqual([
      'overall_grade',
      'club',
      'summary',
      'phases',
      'top_priority',
    ])
  })

  it('schema pins phases array to exactly 6 items', () => {
    const phases = SWING_ANALYSIS_SCHEMA.properties.phases
    expect(phases.minItems).toBe(6)
    expect(phases.maxItems).toBe(6)
  })
})

describe('buildUserPrompt', () => {
  it('includes the club and the pose metrics JSON inside a fenced block', () => {
    const prompt = buildUserPrompt('7-iron', '{"tempoMs":1600}')
    expect(prompt).toContain('Club: 7-iron')
    expect(prompt).toContain('```json')
    expect(prompt).toContain('{"tempoMs":1600}')
  })
})

describe('buildGeminiRequestBody', () => {
  it('wires inlineData, system instruction, and structured-JSON config', () => {
    const body = buildGeminiRequestBody({
      videoBase64: 'AAA=',
      club: '7-iron',
      poseMetricsJson: '{"tempoMs":1600}',
    })
    expect(body.contents[0]?.parts[1]).toEqual({
      inlineData: { mimeType: 'video/mp4', data: 'AAA=' },
    })
    expect(body.generationConfig.responseMimeType).toBe('application/json')
    expect(body.generationConfig.responseSchema).toBe(SWING_ANALYSIS_SCHEMA)
    expect(body.systemInstruction.parts[0]?.text).toMatch(/tour-level golf coach/i)
  })
})

describe('encodeBase64', () => {
  it('encodes bytes the same as a known-good base64 of "golf"', () => {
    const bytes = new TextEncoder().encode('golf')
    expect(encodeBase64(bytes)).toBe('Z29sZg==')
  })

  it('handles empty input', () => {
    expect(encodeBase64(new Uint8Array(0))).toBe('')
  })

  it('handles inputs larger than the internal chunk size', () => {
    const big = new Uint8Array(0x8000 + 17).fill(65)
    const out = encodeBase64(big)
    expect(out.length).toBeGreaterThan(0)
    let binary = ''
    for (let i = 0; i < big.length; i++) binary += String.fromCharCode(big[i]!)
    expect(out).toBe(btoa(binary))
  })
})

describe('extractEmbeddedJSON', () => {
  it('returns null for empty input', () => {
    expect(extractEmbeddedJSON('')).toBeNull()
    expect(extractEmbeddedJSON('   ')).toBeNull()
  })

  it('returns null when no braces are present', () => {
    expect(extractEmbeddedJSON('plain text')).toBeNull()
  })

  it('strips leading/trailing prose around a JSON object', () => {
    const raw = 'Here you go: {"overall_grade":"B"} thanks!'
    expect(extractEmbeddedJSON(raw)).toBe('{"overall_grade":"B"}')
  })

  it('keeps a clean JSON object intact', () => {
    expect(extractEmbeddedJSON('{"k":1}')).toBe('{"k":1}')
  })
})

describe('parseGeminiSSELine', () => {
  it('ignores non-data lines', () => {
    expect(parseGeminiSSELine('event: ping')).toBeNull()
    expect(parseGeminiSSELine('')).toBeNull()
    expect(parseGeminiSSELine('data:')).toBeNull()
  })

  it('extracts the text delta from a candidate event', () => {
    const line = 'data: ' + JSON.stringify({
      candidates: [{ content: { parts: [{ text: 'hello' }] } }],
    })
    const evt = parseGeminiSSELine(line)
    expect(evt?.text).toBe('hello')
    expect(evt?.isDone).toBe(false)
  })

  it('sets isDone for terminal finishReason values', () => {
    for (const reason of ['STOP', 'MAX_TOKENS', 'SAFETY', 'RECITATION', 'OTHER']) {
      const line = 'data: ' + JSON.stringify({ candidates: [{ finishReason: reason }] })
      const evt = parseGeminiSSELine(line)
      expect(evt?.finishReason).toBe(reason)
      expect(evt?.isDone).toBe(true)
    }
  })

  it('handles a trailing CR (SSE per spec uses CRLF on some hosts)', () => {
    const line = 'data: {"candidates":[{"content":{"parts":[{"text":"x"}]}}]}\r'
    expect(parseGeminiSSELine(line)?.text).toBe('x')
  })

  it('returns null on malformed JSON payload', () => {
    expect(parseGeminiSSELine('data: {not json')).toBeNull()
  })
})

describe('userMessageForFinishReason', () => {
  it('maps known reasons to user-friendly text', () => {
    expect(userMessageForFinishReason('MAX_TOKENS')).toMatch(/cut off/i)
    expect(userMessageForFinishReason('SAFETY')).toMatch(/safety/i)
    expect(userMessageForFinishReason('RECITATION')).toMatch(/content restrictions/i)
    expect(userMessageForFinishReason('OTHER')).toMatch(/unexpected/i)
  })

  it('falls back for unknown reasons', () => {
    expect(userMessageForFinishReason(undefined)).toMatch(/Couldn’t analyze/i)
    expect(userMessageForFinishReason('WEIRD')).toMatch(/Couldn’t analyze/i)
  })
})
