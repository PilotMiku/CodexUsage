#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

out=.build/tests
mkdir -p "$out"
compiler=(swiftc -swift-version 5 -target "$(uname -m)-apple-macos26.0")
core=(Sources/{Localization,Usage,Analytics}.swift)

echo "Building tests…"
"${compiler[@]}" Sources/Localization.swift Tests/LocalizationTests.swift -o "$out/language"
"${compiler[@]}" Sources/Usage.swift Tests/Index.swift -o "$out/index"
"${compiler[@]}" "${core[@]}" Tests/AnalyticsTests.swift -o "$out/analytics"
"${compiler[@]}" "${core[@]}" Sources/Recap.swift Tests/RecapTests.swift -o "$out/recap"
"${compiler[@]}" -D CHECK "${core[@]}" Sources/Store.swift Tests/StoreTests.swift -o "$out/store"

"$out/language"
"$out/index"
for language in en zh; do
    echo "Checking analytics, CSV and recaps ($language)…"
    CODEX_USAGE_LANGUAGE="$language" "$out/analytics"
    CODEX_USAGE_LANGUAGE="$language" "$out/recap"
done

# Each Store process creates its own temporary logs and cache.
echo "Waiting for the 30-second automatic refresh in both languages…"
CODEX_USAGE_LANGUAGE=en "$out/store" &
english_pid=$!
CODEX_USAGE_LANGUAGE=zh "$out/store" &
chinese_pid=$!
status=0
wait "$english_pid" || { echo "Store test failed (en)" >&2; status=1; }
wait "$chinese_pid" || { echo "Store test failed (zh)" >&2; status=1; }
exit "$status"
