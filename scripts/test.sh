#!/bin/bash
# Builds and runs the unit tests on one booted simulator, without cloning it.
# Usage: scripts/test.sh <simulator id> [test filter, such as RetoldTests/ManuscriptCodecTests]
set -uo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
filter=(); [ -n "${2:-}" ] && filter=("-only-testing:$2")
xcodebuild test -project Retold.xcodeproj -scheme Retold -destination "id=$1" -derivedDataPath build/dd \
  -parallel-testing-enabled NO ${filter[@]+"${filter[@]}"} > build/test.log 2>&1
status=$?
grep -E "\.swift:[0-9]+:[0-9]+: (error|warning)|error: |✘|✔ Test run with|\*\* TEST" build/test.log | grep -v ProcessSuspension \
  | sort -u | tail -60
exit $status
