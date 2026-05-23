# Golf Coach — Agent Instructions

Native iOS app + Cloudflare Worker that grades a single golf-swing clip phase-by-phase via Gemini 3.5-flash, gated by Sign in with Apple.

## Stack

- **iOS**: programmatic UIKit, MVVM with Combine `PassthroughSubject`, GRDB (SQLite), Swift 6 strict concurrency, iOS 18+ deployment target, iPhone-only.
- **Worker**: Cloudflare Workers (Free plan), Hono v4, jose v6, D1 + KV. Production URL is in `.env.local` as `GOLF_COACH_WORKER_URL` and mirrored into `golf-coach/Secrets.swift`.
- **Model**: `gemini-3.5-flash` via `streamGenerateContent?alt=sse` with `inlineData` (no Files API — 100 MB inline limit since Jan 2026).
- **Live Activity**: ActivityKit Lock-Screen + Dynamic Island widget in `golf-coach-LiveActivity` target.

## Code style (non-negotiable)

- `final class` for classes; `nonisolated struct: Sendable` for value types.
- `@available(*, unavailable) required init?(coder: NSCoder) { fatalError() }` on every custom view.
- Programmatic only — no storyboards, no XIBs, no `Main.storyboard`. UIStackView first, then anchors.
- ViewModels expose `PassthroughSubject<T, Never>` (never `@Published`). View controllers bind in `viewDidLoad`, hold `Set<AnyCancellable>`, are `@MainActor`.
- Protocols (`AnalysisProviding`, `PoseEstimating`, `CameraCapturing`) define service surfaces; concrete singletons (`.shared`) injected through inits with default values.
- GRDB: `nonisolated struct` records, migrations via `DatabaseMigrator.registerMigration("vN")`, never edited after release.
- `UIBackgroundConfiguration.listCell()` on every list cell (Liquid Glass-aware in iOS 26).
- Symbol effects: `addSymbolEffect(.pulse, options: .repeat(.continuous))` on active steps, `.bounce` + `.replace` on completion.
- No comments, no MARK statements, no file headers. SPM only.
- Swift Testing (`@Test`, `#expect`) for the test target — never XCTest in new files.

## Logging — agents read this

`AppLogger` mirrors every call to **both** os_log AND `Library/Logs/golf-coach.log` inside the app sandbox. File rotates at 2 MB to `golf-coach.previous.log`. Each line:

```
<ISO8601 with fractional seconds> [<pid>] [<level>] [<category>] <message>
```

Levels: `debug`, `info`, `warn`, `error`. Categories: `auth`, `capture`, `vision`, `analysis`, `network`, `library`, `ui`, `liveactivity`, `database`, `general`.

**To pull logs from a connected iPhone for debugging:**

```bash
# .env.local is the source of truth for UDID + bundle ID
set -a; . .env.local; set +a

# 1. List devices (if you need to pick a different one)
xcrun devicectl list devices

# 2. Pull the live log file
xcrun devicectl device copy from \
  --device "$GOLF_COACH_DEVICE_UDID" \
  --domain-type appDataContainer \
  --domain-identifier "$GOLF_COACH_BUNDLE_ID" \
  --source Library/Logs/golf-coach.log \
  --destination /tmp/golf-coach.log

# 3. (Optional) Pull the rotated/previous file
xcrun devicectl device copy from \
  --device "$GOLF_COACH_DEVICE_UDID" \
  --domain-type appDataContainer \
  --domain-identifier "$GOLF_COACH_BUNDLE_ID" \
  --source Library/Logs/golf-coach.previous.log \
  --destination /tmp/golf-coach.previous.log

# 4. Grep for what you care about
grep -E '\[(error|warn )\]' /tmp/golf-coach.log
grep '\[auth' /tmp/golf-coach.log
```

The user can also tap **Me → Export logs** to share the file via `UIActivityViewController` (Mail, Messages, AirDrop, Files).

When debugging, prefer pulling the file to scrolling Console.app — the file is structured, complete, and survives app relaunches.

## Build & deploy

### Worker

```bash
cd workers
CLOUDFLARE_API_TOKEN=$(cat ~/.cloudflare-api-token) npx wrangler dev  # local
CLOUDFLARE_API_TOKEN=$(cat ~/.cloudflare-api-token) npx wrangler deploy  # production
npx vitest run  # tests
```

Secrets are managed via `wrangler secret put` (production) or `workers/.dev.vars` (local, gitignored). Required: `GEMINI_API_KEY`, `JWT_SECRET`, `APPLE_BUNDLE_ID`, `APPLE_TEAM_ID`.

### iOS — MANDATORY: use the scripts

The project uses **xcodegen**, so the Xcode project file is derived from `project.yml` and gets regenerated on every build. Two classes of failure follow if you hand-roll `xcodebuild` calls:

1. **Forgot `xcodegen generate`** after adding/removing a source file → new file is not in the build → `Cannot find type X in scope` at link time.
2. **`xcodebuild | xcbeautify | grep "Succeeded"` lies** — xcbeautify swallows stderr, `grep` returns 0 when xcodebuild failed but the failure pattern wasn't matched, and the previous (stale) `golf-coach.debug.dylib` from DerivedData gets installed instead. **The agent then claims a successful deploy while the device is still running yesterday's code.** This happened repeatedly.

**Therefore, every iOS build MUST go through these wrappers — never call `xcodebuild` directly from a one-off Bash command:**

```bash
# Build only, with all the verification baked in
scripts/ios-build.sh                                    # device (iPhone 13 mini)
scripts/ios-build.sh 'platform=iOS Simulator,name=iPhone 17'  # simulator (for tests)

# Build + install + relaunch on the user's iPhone
scripts/ios-deploy.sh                                   # same default device
scripts/ios-deploy.sh <UDID>                            # different device
```

`scripts/ios-build.sh` does these things — together they make stale-build failures impossible to miss:

1. Runs `xcodegen generate` first (no exceptions).
2. Captures xcodebuild's actual exit code via `set -o pipefail` — does not rely on grepping the log.
3. On non-zero exit, surfaces every line containing `error:`, `actor-isolated`, `nonisolated`, `Sendable`, or `FAILED` from the raw log (Swift 6 strict concurrency errors usually hide here).
4. Locates the `.app` bundle in DerivedData and confirms the dylib exists.
5. **Staleness assertion**: finds every `*.swift` file under `golf-coach/`, `golf-coach-LiveActivity/`, and `Shared/` that is newer than the built dylib. If anything matches, the script exits 1 — because a "successful" `xcodebuild` invocation that left source files newer than the binary was a no-op rebuild, and the install will deploy nothing.

`scripts/ios-deploy.sh` wraps `ios-build.sh`, then `xcrun devicectl device install app`, terminates any running instance of the bundle ID, and relaunches.

**Tests** still go through `xcodebuild test` against a simulator destination — wrap that the same way (`scripts/ios-build.sh` builds with the simulator destination; you can add an `ios-test.sh` if needed, but `xcodebuild test` with the same flags works in a pinch).

**If you see "Build Succeeded" without the staleness check confirming `dylib NNNNN bytes · <fresh timestamp>` from the script, the build is suspect — do not deploy.**

## Key files

| File | Responsibility |
|---|---|
| `golf-coach/Services/AuthService.swift` | SIWA + nonce, posts to `/v1/auth/apple`, stores JWT in Keychain. |
| `golf-coach/Services/SwingAnalysisService.swift` | Multipart upload, parses SSE stream into `AnalyzeEvent`s. |
| `golf-coach/Services/PoseEstimator.swift` | `VNVideoProcessor` + `VNDetectHumanBodyPose3DRequest`, derives 6 metrics. Returns `.zero` on A12/A13 devices. |
| `golf-coach/Services/VideoProcessor.swift` | `AVAssetExportPreset1920x1080` H.264 export + thumbnail strip. |
| `golf-coach/Services/CameraService.swift` | `AVCaptureSession` 1080p HEVC + `RotationCoordinator`. Camera Control gated by `session.supportsControls`. |
| `golf-coach/Services/LiveActivityCoordinator.swift` | Manages `Activity<AnalysisAttributes>` lifecycle. |
| `golf-coach/Database/DatabaseManager.swift` | GRDB. `users` + `sessions` tables. Migration `v1`. |
| `Shared/AnalysisAttributes.swift` | `ActivityAttributes` shared between app + widget target. |
| `workers/src/analyze.ts` | Bearer auth, multipart parse, KV rate limit (20/day), `inlineData` upload to Gemini, SSE forward. |
| `workers/src/auth.ts` | Apple JWKS verify via jose, nonce check, mint app JWT (HS256 30d). |

## Conventions to mirror

- See `/Users/marcus/Dev/ios/flaccy` for the canonical UIKit + MVVM + GRDB + AppLogger shape. flaccy's `LibraryViewController` and `GroqService` are the closest references for view controllers and async services.
- **Adding or removing any Swift file**: edit it, then run `scripts/ios-build.sh` (which calls `xcodegen generate` first). Never call `xcodebuild` without the wrapper — see Build & Deploy section above for why.
- Never commit `workers/.dev.vars`, `golf-coach/Secrets.swift`, or any `~/.cloudflare-api-token` / `~/.gemini-api-key` / `~/.golf-coach-jwt-secret`. They're all in `.gitignore`.
- Worker secrets must be set on both production (`wrangler secret put`) AND local (`workers/.dev.vars`) — the two are independent.
- Swift 6 strict concurrency is on. Common gotchas:
  - `nonisolated` protocol callbacks (`UINavigationControllerDelegate`, `PHPickerViewControllerDelegate`) can't construct `@MainActor` types. Mark the type's initializer `nonisolated` or drop the class-level `@MainActor`.
  - `PassthroughSubject` outputs from a non-`@MainActor` ViewModel must be `.receive(on: DispatchQueue.main)` before binding to UI.
  - Any value crossing actor boundaries needs `Sendable`. Service protocols (`AnalysisProviding`, `CameraCapturing`, `PoseEstimating`) all declare `Sendable`.

## Configuration

User-specific identifiers (team ID, bundle ID, worker URL, D1 / KV IDs, primary device UDID) live in `.env.local` at the repo root. `.env.local` is gitignored; it's generated by `./setup.sh` on a fresh clone (auto-detecting any existing values), and sourced by `scripts/ios-build.sh`, `scripts/ios-deploy.sh`, and xcodegen via `${GOLF_COACH_TEAM_ID}` / `${GOLF_COACH_BUNDLE_ID}` substitutions in `project.yml`.

To find the user's paired iPhones at any time: `xcrun devicectl list devices`. The default device for build scripts is whatever `GOLF_COACH_DEVICE_UDID` is set to. Pass a different UDID as the first argument to `scripts/ios-deploy.sh` to deploy elsewhere.

A12/A13 devices (iPhone XS / XR / 11) lack `VNDetectHumanBodyPose3DRequest` Neural Engine support and exercise the graceful pose fallback (`PoseMetrics.zero`) — keep one such device around for that path if possible.
