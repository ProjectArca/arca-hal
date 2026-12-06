#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
APP_DIR="$ROOT/libs/arca-hal/tests/e2e_app"
ARCA_CLI="${ARCA_CLI:-$ROOT/arca/target/debug/arca-cli}"
[ -x "$ARCA_CLI" ] || ARCA_CLI="$ROOT/arca/target/release/arca-cli"

if grep -rn 'extern fn' "$ROOT/libs/arca-hal/src" "$APP_DIR/src" >/dev/null 2>&1; then
  echo "FAIL: extern fn forbidden in libs/arca-hal"
  exit 1
fi

BUILD_TMP="/tmp/arca_hal_e2e_build"
rm -rf "$BUILD_TMP"
trap 'rm -rf "$BUILD_TMP"' EXIT

"$ARCA_CLI" check "$APP_DIR/src/main.arca"
(cd "$ROOT/arca" && ARCA_BUILD_DIR="$BUILD_TMP" "$ARCA_CLI" build --no-std --emit-c "$APP_DIR/src/main.arca")

if grep -q 'arca_runtime\.h\|malloc(' "$BUILD_TMP/output.c"; then
  echo "FAIL: --no-std emitted runtime or malloc dependency in output.c"
  exit 1
fi

# Verify freestanding C compilation & executable behavior
zig cc -ffreestanding -O2 "$BUILD_TMP/output.c" -o "$BUILD_TMP/hal_test"
timeout 10 "$BUILD_TMP/hal_test"
echo "PASS: libs/arca-hal --no-std static dispatch + SHT31/BME280 verified (0 malloc, 0 extern fn)!"
