import { describe, expect, it, beforeAll, beforeEach, afterEach, vi } from 'vitest'
import * as jose from 'jose'
import app from '../src/index'
import { makeFakeD1, makeFakeKV } from './helpers/fakes'

const APPLE_BUNDLE_ID = 'com.example.golf-coach'
const APPLE_TEAM_ID = 'AAAA111111'
const JWT_SECRET = 'unit-test-secret-do-not-use'

type AppleKey = {
  privateKey: CryptoKey
  publicKey: CryptoKey
  jwk: jose.JWK
  kid: string
}

async function makeAppleKey(): Promise<AppleKey> {
  const { privateKey, publicKey } = await jose.generateKeyPair('RS256', { extractable: true })
  const jwk = await jose.exportJWK(publicKey)
  jwk.alg = 'RS256'
  jwk.use = 'sig'
  jwk.kid = 'unit-test-key'
  return { privateKey, publicKey, jwk, kid: jwk.kid }
}

async function signSyntheticAppleToken(
  key: AppleKey,
  overrides: Partial<{ sub: string; aud: string; iss: string; nonce: string; email: string; exp: number }> = {}
) {
  const now = Math.floor(Date.now() / 1000)
  return new jose.SignJWT({
    nonce: overrides.nonce,
    email: overrides.email ?? 'tester@example.com',
  })
    .setProtectedHeader({ alg: 'RS256', kid: key.kid })
    .setIssuer(overrides.iss ?? 'https://appleid.apple.com')
    .setAudience(overrides.aud ?? APPLE_BUNDLE_ID)
    .setSubject(overrides.sub ?? 'apple-sub-1')
    .setIssuedAt(now)
    .setExpirationTime(overrides.exp ?? now + 3600)
    .sign(key.privateKey)
}

async function sha256Hex(s: string): Promise<string> {
  const buf = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(s))
  return Array.from(new Uint8Array(buf))
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('')
}

function makeEnv(d1 = makeFakeD1(), kv = makeFakeKV()) {
  return {
    AUTH_DB: d1,
    RATE_LIMITS: kv,
    GEMINI_API_KEY: 'fake-gemini-key',
    JWT_SECRET,
    APPLE_BUNDLE_ID,
    APPLE_TEAM_ID,
    ENVIRONMENT: 'test',
  }
}

let appleKey: AppleKey
let originalFetch: typeof globalThis.fetch

beforeAll(async () => {
  appleKey = await makeAppleKey()
})

beforeEach(() => {
  originalFetch = globalThis.fetch
  globalThis.fetch = vi.fn(async (input: RequestInfo | URL) => {
    const url = typeof input === 'string' ? input : input instanceof URL ? input.toString() : input.url
    if (url === 'https://appleid.apple.com/auth/keys') {
      return new Response(JSON.stringify({ keys: [appleKey.jwk] }), {
        status: 200,
        headers: { 'content-type': 'application/json' },
      })
    }
    throw new Error(`unexpected fetch in test: ${url}`)
  }) as typeof fetch
})

afterEach(() => {
  globalThis.fetch = originalFetch
})

describe('POST /v1/auth/apple', () => {
  it('verifies a synthetic Apple token, creates a user, and mints an app JWT', async () => {
    const nonce = 'raw-nonce-abc'
    const hashedNonce = await sha256Hex(nonce)
    const idToken = await signSyntheticAppleToken(appleKey, { nonce: hashedNonce })

    const env = makeEnv()
    const res = await app.request(
      '/v1/auth/apple',
      {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({
          identityToken: idToken,
          rawNonce: nonce,
          fullName: { givenName: 'Marcus', familyName: 'Test' },
        }),
      },
      env
    )

    expect(res.status).toBe(200)
    const json = (await res.json()) as { token: string; user: { id: string; email: string; name: string } }
    expect(json.token).toMatch(/^eyJ/)
    expect(json.user.email).toBe('tester@example.com')
    expect(json.user.name).toBe('Marcus Test')
  })

  it('rejects a token whose audience does not match APPLE_BUNDLE_ID', async () => {
    const idToken = await signSyntheticAppleToken(appleKey, { aud: 'com.someone.else' })
    const res = await app.request(
      '/v1/auth/apple',
      {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ identityToken: idToken }),
      },
      makeEnv()
    )
    expect(res.status).toBe(401)
  })

  it('rejects a mismatched nonce', async () => {
    const idToken = await signSyntheticAppleToken(appleKey, { nonce: await sha256Hex('a-nonce') })
    const res = await app.request(
      '/v1/auth/apple',
      {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ identityToken: idToken, rawNonce: 'different-nonce' }),
      },
      makeEnv()
    )
    expect(res.status).toBe(401)
    const body = (await res.json()) as { error: string }
    expect(body.error).toBe('nonce_mismatch')
  })

  it('rejects an expired token', async () => {
    const idToken = await signSyntheticAppleToken(appleKey, {
      exp: Math.floor(Date.now() / 1000) - 3600,
    })
    const res = await app.request(
      '/v1/auth/apple',
      {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ identityToken: idToken }),
      },
      makeEnv()
    )
    expect(res.status).toBe(401)
  })

  it('400s on a missing identityToken', async () => {
    const res = await app.request(
      '/v1/auth/apple',
      {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: '{}',
      },
      makeEnv()
    )
    expect(res.status).toBe(400)
  })

  it('400s on invalid JSON', async () => {
    const res = await app.request(
      '/v1/auth/apple',
      {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: 'not-json',
      },
      makeEnv()
    )
    expect(res.status).toBe(400)
  })

  it('reuses the existing user row on a subsequent sign-in (Apple omits name + email after the first time)', async () => {
    const env = makeEnv()
    const first = await signSyntheticAppleToken(appleKey)
    const res1 = await app.request(
      '/v1/auth/apple',
      {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({
          identityToken: first,
          fullName: { givenName: 'Marcus' },
        }),
      },
      env
    )
    expect(res1.status).toBe(200)
    const { user: u1 } = (await res1.json()) as { user: { id: string; name: string } }

    const second = await signSyntheticAppleToken(appleKey)
    const res2 = await app.request(
      '/v1/auth/apple',
      {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ identityToken: second }),
      },
      env
    )
    const { user: u2 } = (await res2.json()) as { user: { id: string; name: string } }
    expect(u2.id).toBe(u1.id)
    expect(u2.name).toBe('Marcus')
  })
})

describe('GET /v1/me', () => {
  it('returns the user row for a valid app JWT', async () => {
    const env = makeEnv()
    const idToken = await signSyntheticAppleToken(appleKey)
    const signInRes = await app.request(
      '/v1/auth/apple',
      {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ identityToken: idToken, fullName: { givenName: 'Marcus' } }),
      },
      env
    )
    const { token } = (await signInRes.json()) as { token: string }

    const meRes = await app.request(
      '/v1/me',
      { method: 'GET', headers: { Authorization: `Bearer ${token}` } },
      env
    )
    expect(meRes.status).toBe(200)
    const { user } = (await meRes.json()) as { user: { name: string } }
    expect(user.name).toBe('Marcus')
  })

  it('401s without a bearer header', async () => {
    const res = await app.request('/v1/me', {}, makeEnv())
    expect(res.status).toBe(401)
  })

  it('401s on a token with the wrong signature', async () => {
    const tampered = await new jose.SignJWT({ uid: 'u-1' })
      .setProtectedHeader({ alg: 'HS256' })
      .setIssuer('golf-coach')
      .setAudience('golf-coach-ios')
      .setExpirationTime('1h')
      .sign(new TextEncoder().encode('a-different-secret'))
    const res = await app.request(
      '/v1/me',
      { headers: { Authorization: `Bearer ${tampered}` } },
      makeEnv()
    )
    expect(res.status).toBe(401)
  })
})
