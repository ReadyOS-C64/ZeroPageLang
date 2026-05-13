#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TOOLING_DIR="$(cd "$ROOT_DIR/.." && pwd)/zig64tooling"
VICE_TASKS="${ZIG64C_VICE_TASKS:-}"
if [[ -z "$VICE_TASKS" ]]; then
  VICE_TASKS_CANDIDATE="$(cd "$ROOT_DIR/.." && pwd)/agenticdevharness/tools/vice_tasks_dotnet/src/ViceTasks.Binary/ViceTasks.Binary.csproj"
  if [[ -f "$VICE_TASKS_CANDIDATE" ]]; then
    VICE_TASKS="$VICE_TASKS_CANDIDATE"
  fi
fi

ZIG="${ZIG64C_ZIG:-$TOOLING_DIR/bin/zig}"
RUN_VICE=0
SKIP_BUILD=0

for arg in "$@"; do
  case "$arg" in
    --vice) RUN_VICE=1 ;;
    --skip-build) SKIP_BUILD=1 ;;
    --help|-h)
      echo "Usage: scripts/verify_small_demos.sh [--skip-build] [--vice]"
      exit 0
      ;;
    *) echo "unknown argument: $arg" >&2; exit 2 ;;
  esac
done

DEMOS=(
  "examples/small/01_border.zig64"
  "examples/small/02_flow.zig64"
  "examples/small/03_functions.zig64"
  "examples/small/04_types.zig64"
  "examples/small/05_struct_fields.zig64"
  "examples/small/06_module_main.zig64"
  "examples/small/07_loop_control.zig64"
  "examples/small/08_assignment_math.zig64"
  "examples/small/09_console_scroll.zig64"
  "examples/small/10_inline_asm.zig64"
  "examples/small/11_strings_petscii.zig64"
  "examples/small/12_mutable_strings.zig64"
  "examples/small/13_string_controls.zig64"
  "examples/small/14_keyboard_input.zig64"
  "examples/small/15_array_lookup.zig64"
)

cd "$ROOT_DIR"
if [[ "$SKIP_BUILD" == "0" ]]; then
  "$ZIG" build
fi

mkdir -p build/small
for demo in "${DEMOS[@]}"; do
  name="$(basename "$demo" .zig64)"
  prg="build/small/$name.prg"
  ./zig-out/bin/zig64c compile "$demo" -o "$prg"
done

if [[ "$RUN_VICE" == "1" ]]; then
  if [[ -z "$VICE_TASKS" || ! -f "$VICE_TASKS" ]]; then
    echo "VICE task harness not found; set ZIG64C_VICE_TASKS=/path/to/ViceTasks.Binary.csproj" >&2
    exit 1
  fi

  for name in 02_flow 03_functions 04_types 05_struct_fields 06_module_main 07_loop_control 08_assignment_math 09_console_scroll 10_inline_asm 11_strings_petscii 12_mutable_strings 13_string_controls 14_keyboard_input 15_array_lookup; do
    prg="build/small/$name.prg"
    plan="build/small/$name.vice.yaml"
    ./zig-out/bin/zig64c run-vice "$prg" -o "$plan"
    dotnet run --project "$VICE_TASKS" -- run-plan --plan "$plan" --no-tui --close-vice
  done
fi

echo "verified ${#DEMOS[@]} small demos"
