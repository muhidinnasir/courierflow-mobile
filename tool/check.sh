#!/usr/bin/env bash
# The checks CI runs, started together. Every one runs even when another fails.
set -uo pipefail
cd "$(dirname "$0")/.."

flutter=(flutter) dart=(dart)
if command -v fvm >/dev/null 2>&1; then
  flutter=(fvm flutter) dart=(fvm dart)
fi

# Resolved once up front: analyze and test would otherwise race to do it.
"${flutter[@]}" pub get >/dev/null || exit 1

logs=$(mktemp -d)
trap 'rm -rf "$logs"' EXIT

"${dart[@]}" format --output=none --set-exit-if-changed lib test >"$logs/format" 2>&1 &
format=$!
"${flutter[@]}" analyze --no-pub >"$logs/analyze" 2>&1 &
analyze=$!
"${flutter[@]}" test --no-pub --timeout=30s --reporter=failures-only >"$logs/test" 2>&1 &
tests=$!

failed=0
for check in "format:$format" "analyze:$analyze" "test:$tests"; do
  if wait "${check#*:}"; then
    echo "ok    ${check%%:*}: $(tail -n 1 "$logs/${check%%:*}" | tr '\r' '\n' | tail -n 1)"
  else
    failed=1
    echo "FAIL  ${check%%:*}"
    tail -n 40 "$logs/${check%%:*}" | cut -c 1-300
  fi
done
exit "$failed"
