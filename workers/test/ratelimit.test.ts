import { describe, expect, it, beforeEach } from 'vitest'
import { checkAndIncrementRateLimit } from '../src/ratelimit'

function makeFakeKV(): KVNamespace {
  const store = new Map<string, string>()
  return {
    get: async (key: string) => store.get(key) ?? null,
    put: async (key: string, value: string) => {
      store.set(key, value)
    },
    delete: async (key: string) => {
      store.delete(key)
    },
    list: async () => ({ keys: [], list_complete: true, cacheStatus: null }),
    getWithMetadata: async () => ({ value: null, metadata: null, cacheStatus: null }),
  } as unknown as KVNamespace
}

describe('checkAndIncrementRateLimit', () => {
  let kv: KVNamespace

  beforeEach(() => {
    kv = makeFakeKV()
  })

  it('allows the first request and reports 19 remaining', async () => {
    const res = await checkAndIncrementRateLimit(kv, 'u-1')
    expect(res.allowed).toBe(true)
    expect(res.usedToday).toBe(1)
    expect(res.remaining).toBe(19)
  })

  it('increments across successive calls', async () => {
    await checkAndIncrementRateLimit(kv, 'u-1')
    await checkAndIncrementRateLimit(kv, 'u-1')
    const third = await checkAndIncrementRateLimit(kv, 'u-1')
    expect(third.usedToday).toBe(3)
    expect(third.remaining).toBe(17)
  })

  it('rejects the 21st request and does not increment the counter', async () => {
    for (let i = 0; i < 20; i++) await checkAndIncrementRateLimit(kv, 'u-1')
    const blocked = await checkAndIncrementRateLimit(kv, 'u-1')
    expect(blocked.allowed).toBe(false)
    expect(blocked.usedToday).toBe(20)
    expect(blocked.remaining).toBe(0)
    const stillBlocked = await checkAndIncrementRateLimit(kv, 'u-1')
    expect(stillBlocked.usedToday).toBe(20)
  })

  it('keeps separate buckets per user', async () => {
    for (let i = 0; i < 5; i++) await checkAndIncrementRateLimit(kv, 'u-1')
    const otherUser = await checkAndIncrementRateLimit(kv, 'u-2')
    expect(otherUser.usedToday).toBe(1)
  })
})
