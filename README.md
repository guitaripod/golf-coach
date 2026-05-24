# Golf Coach

Native iOS app that turns a single short swing clip into structured, honest, phase-by-phase coaching from Google Gemini 3.5 Flash.

## Stack

- **iOS**: programmatic UIKit, MVVM with Combine `PassthroughSubject`, GRDB, Swift 6 strict concurrency, iOS 18+, iPhone-only.
- **Backend**: Cloudflare Worker (Hono v4 + jose v6) proxying Gemini 3.5 Flash via `inlineData`, gated by Sign in with Apple.
- **Live Activity**: ActivityKit Lock-Screen + Dynamic Island widget showing analysis progress.

## Layout

```
golf-coach/                 iOS app target (programmatic UIKit)
golf-coach-LiveActivity/    Widget extension (SwiftUI)
golf-coachTests/            Swift Testing target
Shared/                     Code shared between app + widget
workers/                    Cloudflare Worker (TypeScript)
scripts/                    Build / deploy wrappers
project.yml                 xcodegen spec — Xcode project is regenerated from this
setup.sh                    One-time per-clone configuration
```

## Prerequisites

- macOS with Xcode 26.4+
- [`xcodegen`](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)
- [`xcbeautify`](https://github.com/tuist/xcbeautify) (`brew install xcbeautify`) — optional, prettier build output
- Node.js 20+ for the Worker
- Apple Developer Program membership (for SIWA)
- Cloudflare account (Workers Free plan is sufficient)
- Google AI Studio API key for Gemini

## Configure

The repo intentionally ships no team / bundle / Cloudflare resource IDs. Run the setup script — it will prompt for what it needs and auto-detect anything you already have:

```bash
./setup.sh
```

This writes (all gitignored):
- `.env.local` — sourced by `scripts/ios-build.sh`, `scripts/ios-deploy.sh`, and `xcodegen`.
- `workers/wrangler.jsonc` — populated from `workers/wrangler.example.jsonc` with your D1 + KV IDs.
- `golf-coach/Secrets.swift` — populated from `Secrets.swift.example` with your Worker URL.

You'll need to provide:
- **Apple Team ID** (10 characters, found under Membership at developer.apple.com)
- **Bundle ID** registered as an App ID with the Sign in with Apple capability
- **Worker URL** (`https://<subdomain>.workers.dev`)
- **D1 database ID** and **KV namespace ID** — created with `wrangler` (see Worker section)
- **iPhone UDID** for `scripts/ios-deploy.sh` (`xcrun devicectl list devices`)

## Worker

```bash
cd workers
npm install

# Provision D1 + KV — paste the IDs into .env.local when prompted by ./setup.sh
npx wrangler d1 create golf-coach-auth
npx wrangler kv namespace create RATE_LIMITS

# Apply schema
npx wrangler d1 execute golf-coach-auth --remote --file=schema.sql

# Set secrets (production)
npx wrangler secret put GEMINI_API_KEY
npx wrangler secret put JWT_SECRET           # openssl rand -hex 32
npx wrangler secret put APPLE_BUNDLE_ID      # same as iOS bundle ID
npx wrangler secret put APPLE_TEAM_ID

# Local dev: copy .dev.vars.example → .dev.vars and fill in the same values
cp .dev.vars.example .dev.vars

# Run
npx wrangler dev
curl http://localhost:8787/v1/healthz

# Deploy
npx wrangler deploy

# Test
npx vitest run
```

## iOS

Always build through the script — it runs `xcodegen generate` first, captures the true `xcodebuild` exit code (xcbeautify can mask it), and asserts no source file is newer than the produced binary (otherwise "Build Succeeded" is a lie and you'd deploy stale code):

```bash
# Build (defaults to the device in GOLF_COACH_DEVICE_UDID)
scripts/ios-build.sh

# Build + install + relaunch
scripts/ios-deploy.sh
scripts/ios-deploy.sh <other-UDID>           # override device

# Simulator build (for xcodebuild test)
scripts/ios-build.sh 'platform=iOS Simulator,name=iPhone 17'
```

## Sample assets

Swift unit tests use `golf-coachTests/Fixtures/sample_analysis.json` (committed). The Gemini-direct debug script (`workers/scripts/test-gemini-direct.mjs`) looks for a swing clip at `golf-coachTests/Fixtures/swing.mp4` — drop your own there, or pass a path on the command line. Video files are gitignored.

## License

GPLv3 — see `LICENSE` (will be added).
