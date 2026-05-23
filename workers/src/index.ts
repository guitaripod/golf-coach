import { Hono } from 'hono'
import type { Env } from './env'
import { auth } from './auth'
import { analyze } from './analyze'

const app = new Hono<{ Bindings: Env }>()

app.get('/v1/healthz', (c) =>
  c.json({ ok: true, ts: new Date().toISOString(), env: c.env.ENVIRONMENT })
)

app.route('/', auth)
app.route('/', analyze)

app.onError((err, c) => {
  console.error(`unhandled ${c.req.method} ${c.req.path}:`, err)
  return c.json({ error: 'internal_error' }, 500)
})

app.notFound((c) => c.json({ error: 'not_found', path: c.req.path }, 404))

export default app
