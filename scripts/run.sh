#!/bin/bash
# Builds the app and opens it on one booted simulator. Usage: scripts/run.sh <simulator id> [launch arguments, such as -mock]
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
simulator=$1; shift
xcodebuild build -project Retold.xcodeproj -scheme Retold -destination "id=$simulator" -derivedDataPath build/dd \
  > build/build.log 2>&1 || { grep -E "error: |\*\* BUILD" build/build.log | sort -u; exit 1; }
grep -E "\.swift:[0-9]+:[0-9]+: warning" build/build.log | sort -u || true
xcrun simctl install "$simulator" build/dd/Build/Products/Debug-iphonesimulator/Retold.app
xcrun simctl launch --terminate-running-process "$simulator" com.retold.app "$@"
