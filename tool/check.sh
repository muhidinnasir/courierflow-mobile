#!/usr/bin/env bash
# The checks CI runs, in the same order.
set -euo pipefail
cd "$(dirname "$0")/.."

flutter_cmd=(flutter)
dart_cmd=(dart)
if command -v fvm >/dev/null 2>&1; then
  flutter_cmd=(fvm flutter)
  dart_cmd=(fvm dart)
fi

"${dart_cmd[@]}" format --output=none --set-exit-if-changed lib test
"${flutter_cmd[@]}" analyze
"${flutter_cmd[@]}" test
