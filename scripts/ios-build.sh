#!/bin/bash
# Build the iOS app with full verification.
#
# - Regenerates the Xcode project from project.yml (xcodegen) so newly added
#   source files are always picked up.
# - Captures xcodebuild's true exit code (xcbeautify cannot mask it).
# - On failure, surfaces the first 30 error/warning lines from the raw log.
# - After a successful build, asserts that no source file is newer than the
#   built dylib. If anything is, the build was stale and we abort.
#
# Usage: scripts/ios-build.sh [device-or-simulator-destination]
#   Default destination: connected iPhone 13 mini.

set -u
set -o pipefail

cd "$(dirname "$0")/.."
ROOT="$(pwd)"

if [ ! -f "$ROOT/.env.local" ]; then
    echo "❌ Missing .env.local — run ./setup.sh first."
    exit 1
fi
set -a; . "$ROOT/.env.local"; set +a

if [ -z "${GOLF_COACH_TEAM_ID:-}" ] || [ -z "${GOLF_COACH_BUNDLE_ID:-}" ]; then
    echo "❌ .env.local missing GOLF_COACH_TEAM_ID or GOLF_COACH_BUNDLE_ID. Re-run ./setup.sh."
    exit 1
fi

DEFAULT_DESTINATION="generic/platform=iOS"
if [ -n "${GOLF_COACH_DEVICE_UDID:-}" ]; then
    DEFAULT_DESTINATION="platform=iOS,id=${GOLF_COACH_DEVICE_UDID}"
fi
DESTINATION="${1:-$DEFAULT_DESTINATION}"
LOG=/tmp/golf-coach-build.log

echo "▸ xcodegen generate"
xcodegen generate >/dev/null

echo "▸ xcodebuild ($DESTINATION)"
xcodebuild \
  -project golf-coach.xcodeproj \
  -scheme golf-coach \
  -destination "$DESTINATION" \
  -configuration Debug \
  -allowProvisioningUpdates \
  -skipMacroValidation \
  build \
  > "$LOG" 2>&1
status=$?

if command -v xcbeautify >/dev/null 2>&1; then
  xcbeautify --quieter < "$LOG" || true
fi

if [ $status -ne 0 ]; then
  echo ""
  echo "❌ BUILD FAILED (exit $status). First errors / concurrency complaints:"
  grep -nE "error:|actor-isolated|nonisolated|Sendable|FAILED" "$LOG" | head -40
  exit $status
fi

# Locate the .app bundle for the SDK we actually just built against.
DERIVED="$HOME/Library/Developer/Xcode/DerivedData"
case "$DESTINATION" in
  *"Simulator"*) SDK_DIR="Debug-iphonesimulator" ;;
  *)             SDK_DIR="Debug-iphoneos" ;;
esac
APP_PATHS=("$DERIVED"/golf-coach-*/Build/Products/"$SDK_DIR"/golf-coach.app)
APP="${APP_PATHS[0]}"
if [ ! -d "$APP" ]; then
  echo "❌ Could not locate built .app bundle at $DERIVED/golf-coach-*/Build/Products/$SDK_DIR/golf-coach.app"
  exit 1
fi
DYLIB="$APP/golf-coach.debug.dylib"
if [ ! -f "$DYLIB" ]; then
  echo "❌ Dylib missing at $DYLIB"
  exit 1
fi

# Staleness check: every Swift source must be older than the dylib.
NEWER=$(find golf-coach golf-coach-LiveActivity Shared -name "*.swift" -newer "$DYLIB" 2>/dev/null)
if [ -n "$NEWER" ]; then
  echo ""
  echo "❌ BUILD IS STALE — source files newer than dylib:"
  echo "$NEWER" | sed 's/^/   /'
  echo ""
  echo "   Re-run scripts/ios-build.sh until this list is empty."
  exit 1
fi

DYLIB_SIZE=$(stat -f '%z' "$DYLIB")
echo "✅ Build OK · dylib $(printf "%'d" $DYLIB_SIZE) bytes · $(stat -f '%Sm' "$DYLIB")"
echo "   $APP"
