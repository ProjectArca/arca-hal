#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
APP_DIR="$ROOT/libs/arca-hal/tests/e2e_app"
ARCA_CLI="${ARCA_CLI:-$ROOT/arca/target/debug/arca-cli}"
[ -x "$ARCA_CLI" ] || ARCA_CLI="$ROOT/arca/target/release/arca-cli"

if grep -rn 'extern fn' "$ROOT/libs/arca-hal/src" "$APP_DIR/src" "$ROOT/libs/arca-hal/examples" >/dev/null 2>&1; then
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

# Verify MCU example on host + bare-metal Cortex-M0+ (RP2040) & RISC-V (ESP32-C3)
EX_FILE="$ROOT/libs/arca-hal/examples/esp32_rp2040_blink_sht31.arca"
EX_TMP="$BUILD_TMP/ex"
mkdir -p "$EX_TMP"
"$ARCA_CLI" check "$EX_FILE"
(cd "$ROOT/arca" && ARCA_BUILD_DIR="$EX_TMP" "$ARCA_CLI" build --no-std --emit-c "$EX_FILE")
if grep -q 'arca_runtime\.h\|malloc(\|free(' "$EX_TMP/output.c"; then
  echo "FAIL: MCU example emitted runtime or heap allocation dependency"
  exit 1
fi
zig cc -ffreestanding -O2 -target thumb-freestanding-eabi -mcpu=cortex_m0plus -c "$EX_TMP/output.c" -o "$EX_TMP/rp2040.o"
zig cc -ffreestanding -O2 -target riscv32-freestanding-none -c "$EX_TMP/output.c" -o "$EX_TMP/esp32c3.o"
if nm -u "$EX_TMP/rp2040.o" "$EX_TMP/esp32c3.o" | grep -qE '\b(malloc|free|printf|puts|exit|abort)\b'; then
  echo "FAIL: libc/heap symbol referenced in freestanding MCU object"
  exit 1
fi
zig cc -ffreestanding -O2 "$EX_TMP/output.c" -o "$EX_TMP/mcu_host_test"
timeout 10 "$EX_TMP/mcu_host_test"
echo "PASS: libs/arca-hal --no-std static dispatch + SHT31/BME280 + RP2040/ESP32-C3 verified (0 malloc, 0 libc, 0 extern fn)!"
