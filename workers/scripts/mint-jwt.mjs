import { SignJWT } from 'jose'
import { readFileSync } from 'node:fs'
import { homedir } from 'node:os'
import { resolve } from 'node:path'

const secretPath = resolve(homedir(), '.golf-coach-jwt-secret')
const secret = new TextEncoder().encode(readFileSync(secretPath, 'utf8').trim())

const uid = process.argv[2] || 'dev-test-user'
const email = process.argv[3] || 'dev@example.com'

const token = await new SignJWT({ uid, email })
  .setProtectedHeader({ alg: 'HS256' })
  .setIssuedAt()
  .setExpirationTime('30d')
  .setIssuer('golf-coach')
  .setAudience('golf-coach-ios')
  .setSubject(uid)
  .sign(secret)

process.stdout.write(token)
