# Contributing

Thanks for your interest. golf-coach is a personal project but PRs that fix bugs, improve UX, or extend the Worker are welcome.

## Getting set up

```bash
git clone <repo>
cd golf-coach
./setup.sh             # prompts for your team / bundle / Cloudflare IDs
cd workers && npm install
```

`setup.sh` writes three gitignored files: `.env.local` (sourced by build scripts and xcodegen), `workers/wrangler.jsonc` (your D1 + KV IDs), `workers/.dev.vars` (local secrets — fill in `GEMINI_API_KEY` and `JWT_SECRET` manually after `setup.sh` finishes), and `golf-coach/Secrets.swift` (Worker URL).

You will need:
- An Apple Developer Program account (for Sign in with Apple)
- A Cloudflare account (Workers Free plan is fine)
- A Google AI Studio API key for Gemini

## Running things

```bash
# Worker (local)
cd workers && npx wrangler dev

# Worker tests
cd workers && npm test
cd workers && npm run typecheck:tests

# iOS — ALWAYS through the wrapper, never raw xcodebuild (see CLAUDE.md for why)
scripts/ios-build.sh                                    # default device
scripts/ios-build.sh 'platform=iOS Simulator,name=iPhone 17'

scripts/ios-deploy.sh                                   # build + install + relaunch
```

## Code conventions

See `CLAUDE.md` for the full convention sheet. Highlights:

- **iOS**: programmatic UIKit, MVVM with `PassthroughSubject`, GRDB, Swift 6 strict concurrency. No storyboards, no XIBs, no SwiftUI in the main target (only in the Live Activity widget). No code comments — extract intent into well-named methods instead. No file headers.
- **Worker**: TypeScript on Hono v4. Strict mode. No dependencies beyond `hono` and `jose`.
- **Adding or removing a Swift file**: edit, then `scripts/ios-build.sh` (which runs `xcodegen generate` first). Never call `xcodebuild` directly.
- **Commits**: present-tense imperative subject line (≤ 70 chars), explain the *why* in the body when non-obvious.

## Tests

Add a test alongside your change wherever practical:
- Worker logic → `workers/test/*.test.ts` (vitest, Swift Testing-style assertions).
- iOS model / pure-function logic → `golf-coachTests/*.swift` (Swift Testing — `@Test`, `#expect`).

Don't add tests that mock the database, network, or filesystem to the point of testing the mocks themselves. Prefer real D1 / real KV (in-memory fakes are fine) and small integration-flavored unit tests.

## Reporting bugs

Open an issue with:
- iOS version + device model (or simulator name)
- Steps to reproduce
- Relevant lines from `Library/Logs/golf-coach.log` (the app exposes it via **Me → Export logs**; see CLAUDE.md for the `devicectl device copy from` command if you have shell access to a paired iPhone)

## Pull requests

- Branch off `master`.
- One logical change per PR.
- Make sure `cd workers && npm test && npm run typecheck && npm run typecheck:tests` is green.
- Make sure `scripts/ios-build.sh` is green for both device and a simulator destination.
- Don't commit `.env.local`, `workers/wrangler.jsonc`, `workers/.dev.vars`, or `golf-coach/Secrets.swift` (all gitignored).
