#!/bin/bash
# Build + install + launch on the connected iPhone.
#
# Wraps scripts/ios-build.sh (which already asserts the build is fresh) and
# adds a clean install + terminate-old-instance + launch.

set -u
set -o pipefail

cd "$(dirname "$0")/.."
ROOT="$(pwd)"

if [ ! -f "$ROOT/.env.local" ]; then
    echo "❌ Missing .env.local — run ./setup.sh first."
    exit 1
fi
set -a; . "$ROOT/.env.local"; set +a

DEVICE_UDID="${1:-${GOLF_COACH_DEVICE_UDID:-}}"
if [ -z "$DEVICE_UDID" ]; then
    echo "❌ No device UDID. Either pass as the first argument or set GOLF_COACH_DEVICE_UDID in .env.local"
    exit 1
fi
BUNDLE_ID="$GOLF_COACH_BUNDLE_ID"

./scripts/ios-build.sh "platform=iOS,id=$DEVICE_UDID"
BUILD_STATUS=$?
if [ $BUILD_STATUS -ne 0 ]; then exit $BUILD_STATUS; fi

APP="$(ls -d "$HOME/Library/Developer/Xcode/DerivedData/golf-coach-"*/Build/Products/Debug-iphoneos/golf-coach.app | head -1)"

echo "▸ installing on $DEVICE_UDID"
xcrun devicectl device install app --device "$DEVICE_UDID" "$APP" 2>&1 | grep -E "installed|bundleID|error:" | head -3

PID=$(xcrun devicectl device info processes --device "$DEVICE_UDID" 2>/dev/null \
       | awk -v b="$BUNDLE_ID" '$0 ~ b".app/golf-coach " {print $1; exit}')
if [ -n "$PID" ]; then
  echo "▸ terminating PID $PID"
  xcrun devicectl device process terminate --device "$DEVICE_UDID" --pid "$PID" 2>&1 | grep -v "Acquired\|Enabling\|manage create\|Failed to load" | tail -1 || true
fi

echo "▸ launching"
xcrun devicectl device process launch --device "$DEVICE_UDID" "$BUNDLE_ID" \
  2>&1 | grep -v "Acquired\|Enabling\|Failed to load\|manage create" | tail -2
