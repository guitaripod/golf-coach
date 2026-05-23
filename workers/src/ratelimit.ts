const DAILY_LIMIT = 20

export type RateLimitResult = { allowed: boolean; remaining: number; usedToday: number }

export async function checkAndIncrementRateLimit(
  kv: KVNamespace,
  uid: string
): Promise<RateLimitResult> {
  const today = new Date().toISOString().slice(0, 10)
  const key = `rate:${uid}:${today}`
  const current = parseInt((await kv.get(key)) ?? '0', 10)
  if (current >= DAILY_LIMIT) {
    return { allowed: false, remaining: 0, usedToday: current }
  }
  const next = current + 1
  await kv.put(key, String(next), { expirationTtl: 60 * 60 * 26 })
  return { allowed: true, remaining: DAILY_LIMIT - next, usedToday: next }
}
