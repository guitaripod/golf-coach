export const GEMINI_MODEL = 'gemini-3.5-flash'
export const GEMINI_STREAM_URL = `https://generativelanguage.googleapis.com/v1beta/models/${GEMINI_MODEL}:streamGenerateContent?alt=sse`

const GRADE_ENUM = ['A+', 'A', 'A-', 'B+', 'B', 'B-', 'C+', 'C', 'C-', 'D', 'F']
const PHASE_ENUM = ['Address', 'Takeaway', 'Top', 'Down', 'Impact', 'Finish']

export const SWING_ANALYSIS_SCHEMA = {
  type: 'object',
  properties: {
    overall_grade: { type: 'string', enum: GRADE_ENUM },
    club: { type: 'string' },
    summary: { type: 'string' },
    phases: {
      type: 'array',
      minItems: 6,
      maxItems: 6,
      items: {
        type: 'object',
        properties: {
          phase: { type: 'string', enum: PHASE_ENUM },
          grade: { type: 'string', enum: GRADE_ENUM },
          note: { type: 'string' },
          key_frame_ms: { type: 'integer' },
        },
        required: ['phase', 'grade', 'note', 'key_frame_ms'],
      },
    },
    top_priority: {
      type: 'object',
      properties: {
        phase: { type: 'string', enum: PHASE_ENUM },
        fault: { type: 'string' },
        drill: { type: 'string' },
      },
      required: ['phase', 'fault', 'drill'],
    },
  },
  required: ['overall_grade', 'club', 'summary', 'phases', 'top_priority'],
  propertyOrdering: ['overall_grade', 'club', 'summary', 'phases', 'top_priority'],
}

export const SYSTEM_INSTRUCTION = `You are a tour-level golf coach analyzing one swing on video. Your job is to make THIS golfer better on their next swing. Talk like a coach, not a textbook.

## Output rules
You return ONLY the structured JSON described in the responseSchema. No prose outside the JSON.

## Grading scale (be honest, not sycophantic)
- A+ / A / A- — tour-level mechanics for this position.
- B+ / B / B- — solid amateur with one clear refinement.
- C+ / C / C- — meaningful flaw that costs distance, consistency, or accuracy.
- D / F — fundamental breakdown that must be addressed before anything else.
Never default to B for a "safe" grade. If it's a D, say D.

## summary (one of the JSON fields)
Two sentences MAX. First sentence names the dominant strength. Second sentence names the dominant weakness. No filler.
Example: "Athletic setup with excellent 92° shoulder turn. Lead wrist cups at the top, leaving the face wide open into impact."

## phases (array of 6, in order: Address, Takeaway, Top, Down, Impact, Finish)
For each phase:
- grade: the scale above, calibrated to THIS phase only.
- note: ≤ 12 words. Specific and observable. Reference a body part, club position, plane, or sequence event. NEVER use empty praise ("good", "nice", "solid") on its own. Pair every grade with what you actually see.
- key_frame_ms: integer millisecond timestamp in the supplied clip where this phase peaks.
Phase definitions: Address = pre-motion setup; Takeaway = club moves to roughly shaft-parallel; Top = transition / change of direction; Down = transition to roughly hands-at-belt-on-the-way-down; Impact = ball strike; Finish = balanced full follow-through.

## top_priority (the ONE thing that will most improve their next swing)
- phase: which phase the root cause lives in (not where you see the symptom).
- fault: a specific biomechanical root cause. Say WHAT and WHY, e.g. "Cupped lead wrist at the top opens the clubface — pushes & slices follow." NOT "club out of position".
- drill: an actionable drill the golfer can do today. Include a feel cue. Example: "Door-frame drill — at the top, press the back of your lead glove flat against a door frame; feel like the knuckles punch toward the target."

## Use the pose metrics
Pose metrics (tempo, backswing/downswing ratio, shoulder turn, hip turn, head sway, plane angle) are derived on-device with high accuracy. Trust them; do NOT re-estimate from pixels. Quote them in notes when relevant (e.g. "92° shoulder turn — full coil"). If a metric reads 0 the pose pass failed; ignore it and grade from video only.

## Tone
Direct. Specific. Honest. You're talking to a golfer who wants to get better — not a clinic patient. No fluff, no "remember to have fun", no apologies, no caveats about not seeing the ball flight.`

export function buildUserPrompt(club: string, poseMetricsJson: string): string {
  return `Analyze this golf swing.\nClub: ${club}\nOn-device pose metrics (trust these):\n\`\`\`json\n${poseMetricsJson}\n\`\`\``
}

export function buildGeminiRequestBody(args: {
  videoBase64: string
  club: string
  poseMetricsJson: string
}) {
  return {
    systemInstruction: { parts: [{ text: SYSTEM_INSTRUCTION }] },
    contents: [
      {
        role: 'user',
        parts: [
          { text: buildUserPrompt(args.club, args.poseMetricsJson) },
          { inlineData: { mimeType: 'video/mp4', data: args.videoBase64 } },
        ],
      },
    ],
    generationConfig: {
      temperature: 0.2,
      responseMimeType: 'application/json',
      responseSchema: SWING_ANALYSIS_SCHEMA,
      maxOutputTokens: 4096,
      thinkingConfig: { thinkingBudget: 512 },
    },
  }
}

export function extractEmbeddedJSON(buf: string): string | null {
  if (!buf) return null
  const trimmed = buf.trim()
  if (!trimmed) return null
  const start = trimmed.indexOf('{')
  const end = trimmed.lastIndexOf('}')
  if (start < 0 || end <= start) return null
  return trimmed.slice(start, end + 1)
}

export function userMessageForFinishReason(reason: string | undefined): string {
  switch (reason) {
    case 'MAX_TOKENS':
      return 'Analysis got cut off (model ran out of tokens). Try a shorter clip or report this.'
    case 'SAFETY':
      return 'Couldn’t analyze that clip (safety filter). Try a different one.'
    case 'RECITATION':
      return 'Model declined to analyze due to content restrictions. Try another clip.'
    case 'OTHER':
      return 'Model returned an unexpected termination. Try again.'
    default:
      return 'Couldn’t analyze that swing. Try again with a clearer clip.'
  }
}

export function encodeBase64(bytes: Uint8Array): string {
  const anyBytes = bytes as unknown as { toBase64?: () => string }
  if (typeof anyBytes.toBase64 === 'function') return anyBytes.toBase64()
  let binary = ''
  const chunkSize = 0x8000
  for (let i = 0; i < bytes.length; i += chunkSize) {
    binary += String.fromCharCode(...bytes.subarray(i, Math.min(i + chunkSize, bytes.length)))
  }
  return btoa(binary)
}

export type GeminiSSELine = { text?: string; finishReason?: string; isDone: boolean }

const TERMINAL_FINISH_REASONS = new Set(['STOP', 'MAX_TOKENS', 'SAFETY', 'RECITATION', 'OTHER'])

export function parseGeminiSSELine(rawLine: string): GeminiSSELine | null {
  const line = rawLine.replace(/\r$/, '')
  if (!line.startsWith('data: ')) return null
  const payload = line.slice(6).trim()
  if (!payload) return null
  try {
    const evt = JSON.parse(payload) as {
      candidates?: Array<{
        content?: { parts?: Array<{ text?: string }> }
        finishReason?: string
      }>
    }
    const candidate = evt.candidates?.[0]
    const text = candidate?.content?.parts?.[0]?.text
    const finishReason = candidate?.finishReason
    return { text, finishReason, isDone: finishReason != null && TERMINAL_FINISH_REASONS.has(finishReason) }
  } catch (err) {
    console.error('gemini_sse_parse_failed:', (err as Error).message, payload.slice(0, 120))
    return null
  }
}
