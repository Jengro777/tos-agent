#!/usr/bin/env bash
set -euo pipefail

web_dir="${1:-build/web}"
repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

fail() {
  echo "Web build verification failed: $*" >&2
  exit 1
}

[[ -d "$web_dir" ]] || fail "directory not found: $web_dir"

shopt -s nullglob
for pattern in 'main.dart.*.wasm' 'main.dart.*.mjs' 'main.dart.*.js'; do
  files=("$web_dir"/$pattern)
  ((${#files[@]} > 0)) || fail "missing $pattern"
done

[[ -f "$web_dir/precache_manifest.json" ]] ||
  fail "missing precache_manifest.json"
[[ -f "$web_dir/_headers" ]] || fail "missing Cloudflare _headers"

bootstrap="$repo_root/web/flutter_bootstrap.js"
[[ -f "$bootstrap" ]] || fail "missing web/flutter_bootstrap.js"
if grep -q 'serviceWorkerSettings' "$bootstrap"; then
  fail "legacy service worker settings are still referenced"
fi
for engine in webkit gecko; do
  grep -q "$engine: true" "$bootstrap" ||
    fail "WASM is not enabled for $engine"
done

for header in \
  'Cross-Origin-Opener-Policy: same-origin' \
  'Cross-Origin-Embedder-Policy: credentialless'; do
  grep -Fq "$header" "$web_dir/_headers" ||
    fail "missing header: $header"
done

echo "Web build verification passed."
