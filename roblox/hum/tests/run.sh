#!/usr/bin/env bash
# Run the local Luau tests (needs the luau CLI: LUAU=/path/to/luau) after python3 tools/build_place.py
set -euo pipefail
cd "$(dirname "$0")"
LUAU="${LUAU:-luau}"
status=0
for t in *.test.luau; do
  echo "== $t"
  out=$("$LUAU" "$t" 2>&1) || status=1
  echo "$out"
  echo "$out" | grep -q "ALL PASSED" || status=1
done
exit $status
