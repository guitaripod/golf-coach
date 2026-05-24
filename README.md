# Golf Coach

[![worker](https://github.com/guitaripod/golf-coach/actions/workflows/worker.yml/badge.svg)](https://github.com/guitaripod/golf-coach/actions/workflows/worker.yml)
[![ios](https://github.com/guitaripod/golf-coach/actions/workflows/ios.yml/badge.svg)](https://github.com/guitaripod/golf-coach/actions/workflows/ios.yml)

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
workers/                    Cloudflare Worker (TypeScript) + vitest suite
scripts/                    Build / deploy wrappers
project.yml                 xcodegen spec — Xcode project is regenerated from this
setup.sh                    One-time per-clone configuration
```

## Quick start

```bash
git clone <repo> && cd golf-coach
./setup.sh                 # prereq check + prompts for identifiers
cd workers && npm install
```

Then deploy the Worker and run the iOS app — see [Worker](#worker) and [iOS](#ios) below.

## Prerequisites

- macOS with Xcode 26.4+
- [`xcodegen`](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)
- [`xcbeautify`](https://github.com/tuist/xcbeautify) (`brew install xcbeautify`) — optional, prettier build output
- Node.js 20+ for the Worker
- Apple Developer Program membership (for Sign in with Apple)
- Cloudflare account (Workers Free plan is fine)
- Google AI Studio API key for Gemini

## Configure

The repo intentionally ships no team / bundle / Cloudflare resource IDs. `./setup.sh` prompts for what it needs (auto-detecting anything you already have) and writes four gitignored files:

| File | Contents |
|---|---|
| `.env.local` | Team / bundle / Worker URL / D1 / KV / device UDID. Sourced by build scripts and read by xcodegen. |
| `workers/wrangler.jsonc` | Your D1 + KV IDs (from `workers/wrangler.example.jsonc`). |
| `workers/.dev.vars` | Local Worker secrets — `GEMINI_API_KEY` and `JWT_SECRET` need to be filled in by hand after setup. |
| `golf-coach/Secrets.swift` | The Worker base URL the iOS app talks to. |

You'll need to provide:

- **Apple Team ID** (10 characters — Membership at developer.apple.com)
- **Bundle ID** registered as an App ID with the Sign in with Apple capability
- **Worker URL** (`https://<subdomain>.workers.dev`)
- **D1 database ID** and **KV namespace ID** — created with `wrangler` (see below)
- **iPhone UDID** for `scripts/ios-deploy.sh` (`xcrun devicectl list devices`)
- **Gemini API key** and a fresh `JWT_SECRET` (`openssl rand -hex 32`) — added by hand to `workers/.dev.vars` and via `wrangler secret put` for production

## Worker

```bash
cd workers

# One-time provisioning
npx wrangler d1 create golf-coach-auth          # paste database_id into .env.local
npx wrangler kv namespace create RATE_LIMITS    # paste id into .env.local
./setup.sh                                      # (from repo root) re-runs setup to regenerate wrangler.jsonc
npx wrangler d1 execute golf-coach-auth --remote --file=schema.sql

# Production secrets
npx wrangler secret put GEMINI_API_KEY
npx wrangler secret put JWT_SECRET              # openssl rand -hex 32
npx wrangler secret put APPLE_BUNDLE_ID
npx wrangler secret put APPLE_TEAM_ID

# Run + test
npx wrangler dev                                # local
curl http://localhost:8787/v1/healthz
npx wrangler deploy                             # production
npm test                                        # vitest (50 tests)
npm run typecheck && npm run typecheck:tests
```

## iOS

Always build through the script — it runs `xcodegen generate` first, captures the true `xcodebuild` exit code (xcbeautify can mask it), and asserts no source file is newer than the produced binary (a "Build Succeeded" with a stale dylib will deploy yesterday's code otherwise):

```bash
scripts/ios-build.sh                                            # device (UDID from .env.local)
scripts/ios-build.sh 'platform=iOS Simulator,name=iPhone 17'    # simulator

scripts/ios-deploy.sh                                           # build + install + relaunch
scripts/ios-deploy.sh <UDID>                                    # override device
```

The Swift Testing suite lives at `golf-coachTests/`. Run via `xcodebuild test` against a simulator destination.

## Sample assets

Swift unit tests use `golf-coachTests/Fixtures/sample_analysis.json` (committed). The Gemini-direct debug script (`workers/scripts/test-gemini-direct.mjs`) looks for a swing clip at `golf-coachTests/Fixtures/swing.mp4` — drop your own there, or pass a path on the command line. Video files are gitignored.

## Contributing

See [`CONTRIBUTING.md`](CONTRIBUTING.md). For the convention sheet and architecture notes, see [`CLAUDE.md`](CLAUDE.md) (written for AI agents but applies to humans equally).

## License

GPLv3 — see `LICENSE` (will be added).
