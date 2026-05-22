#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TOOLING_DIR="$(cd "$ROOT_DIR/.." && pwd)/zig64tooling"
ZIG="${ZAG64C_ZIG:-$TOOLING_DIR/bin/zig}"
TASS64="${ZAG64C_64TASS:-$TOOLING_DIR/bin/64tass}"

if [[ ! -x "$TASS64" ]]; then
  echo "64tass not found or not executable: $TASS64" >&2
  exit 1
fi

cd "$ROOT_DIR"
if [[ ! -x ./zig-out/bin/zag64c ]]; then
  "$ZIG" build >/dev/null
fi

OUT_DIR="build/section-marker-test"
rm -rf "$OUT_DIR"
mkdir -p "$OUT_DIR"

SOURCES=(
  "examples/small/03_functions.zag64"
  "examples/small/06_module_main.zag64"
  "examples/small/11_strings_petscii.zag64"
  "examples/small/18_switch_dispatch.zag64"
  "tests/fixtures/pass/module_rodata_main.zag64"
  "tests/fixtures/emu/lang/pass/parity/calls/function_params_locals.zag64"
  "tests/fixtures/emu/lang/pass/parity/abi/static_frame_metadata.zag64"
  "examples/small/28_static_calls_stack_helper.zag64"
  "examples/small/29_module_rodata_assets.zag64"
  "examples/small/30_stack_main_calls_static_helper.zag64"
  "examples/small/31_stack_calls_stack_helper.zag64"
  "examples/small/32_stack_recursive_border.zag64"
  "examples/small/33_reu_copy_smoke.zag64"
  "examples/small/34_near_heap_arena.zag64"
  "examples/small/35_fixed_heap_blocks.zag64"
  "examples/small/36_far_reu_arena.zag64"
  "examples/small/37_far_reu_struct_view.zag64"
  "examples/small/38_far_reu_materialize_flush.zag64"
  "examples/small/39_far_reu_materialize_range.zag64"
  "examples/small/40_module_metadata.zag64"
  "examples/small/41_module_binary.zag64"
  "examples/small/42_module_ordinals_relocs.zag64"
  "examples/small/43_module_rodata_relocs.zag64"
  "examples/small/44_module_loader_window.zag64"
  "examples/small/45_module_relocation_sim.zag64"
  "examples/small/46_module_runtime_load_window.zag64"
  "examples/small/47_module_registry_state.zag64"
  "examples/small/48_module_unload_state.zag64"
  "examples/small/49_module_dynamic_call.zag64"
  "examples/small/50_module_disk_load.zag64"
  "examples/small/51_module_disk_load_real.zag64"
  "examples/small/52_module_preload_policy.zag64"
  "examples/small/53_module_on_demand_policy.zag64"
  "examples/small/54_module_dependency_metadata.zag64"
  "examples/small/55_module_registry_plan.zag64"
  "examples/small/56_module_disk_reload_matrix.zag64"
  "examples/small/57_module_disk_manifest.zag64"
  "examples/small/58_module_registry_rows.zag64"
  "examples/small/59_module_dependency_disk_load.zag64"
  "examples/small/60_module_dependency_call.zag64"
  "examples/small/61_module_dependency_unload.zag64"
  "examples/small/62_module_typed_dependency_call.zag64"
  "examples/small/63_module_typed_dependency_lifecycle.zag64"
  "examples/small/64_module_typed_current_binding.zag64"
  "examples/small/65_module_state_metadata.zag64"
  "examples/small/66_module_state_runtime.zag64"
  "examples/small/67_module_dependency_state_metadata.zag64"
  "examples/small/68_module_dependency_state_runtime.zag64"
  "examples/small/69_module_dependency_preload_policy.zag64"
  "examples/small/70_module_dependency_on_demand_policy.zag64"
  "examples/small/71_module_dependency_refcount.zag64"
  "examples/small/72_module_dependency_graph_metadata.zag64"
  "examples/small/73_module_dependency_graph_load.zag64"
  "examples/small/74_module_dependency_graph_on_demand_policy.zag64"
  "examples/small/75_module_dependency_graph_preload_policy.zag64"
  "examples/small/76_module_typed_dependency_graph_lifecycle.zag64"
  "examples/small/77_module_dependency_graph_acquire.zag64"
  "examples/small/78_module_dependency_graph_release.zag64"
  "examples/small/79_module_typed_dependency_graph_ownership.zag64"
  "examples/small/80_module_graph_node_sidecars.zag64"
  "examples/small/81_module_graph_node_call.zag64"
  "examples/small/82_module_typed_graph_node_binding.zag64"
  "examples/small/83_module_multi_window_metadata.zag64"
  "examples/small/84_module_multi_window_dispatch.zag64"
  "examples/small/85_module_typed_multi_window_binding.zag64"
  "examples/small/86_module_basic_bank_metadata.zag64"
  "examples/small/87_module_current_basic_bank.zag64"
  "examples/small/88_module_typed_basic_bank_window.zag64"
  "examples/small/89_module_kernal_bank_metadata.zag64"
  "examples/small/90_module_current_kernal_bank.zag64"
  "examples/small/91_module_typed_kernal_bank_window.zag64"
)

check_contains() {
  local file="$1"
  local needle="$2"
  if ! grep -Fq "$needle" "$file"; then
    echo "missing section marker in $file: $needle" >&2
    exit 1
  fi
}

checked=0
for src in "${SOURCES[@]}"; do
  name="$(basename "$src" .zag64)"
  asm="$OUT_DIR/$name.asm"
  stripped="$OUT_DIR/$name.no-section-comments.asm"
  prg="$OUT_DIR/$name.prg"
  cli_prg="$OUT_DIR/$name.cli.prg"
  map="$cli_prg.z64map.json"
  stripped_prg="$OUT_DIR/$name.no-section-comments.prg"

  if [[ "$name" == "60_module_dependency_call" ]]; then
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/math_core_dispatch.zag64 -o "$OUT_DIR/60_mathcore.prg" >/dev/null
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/pathing_dispatch.zag64 -o "$OUT_DIR/60_pathing.prg" >/dev/null
    ./zig-out/bin/zag64c asm "$src" -o "$asm" \
      --dependency-module math_core="$OUT_DIR/60_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/60_mathcore.prg.z64mod.relocsim.json" \
      --dependency-module pathing="$OUT_DIR/60_pathing.prg.z64mod.json" \
      --dependency-relocsim pathing="$OUT_DIR/60_pathing.prg.z64mod.relocsim.json" >/dev/null
    ./zig-out/bin/zag64c compile "$src" -o "$cli_prg" \
      --dependency-module math_core="$OUT_DIR/60_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/60_mathcore.prg.z64mod.relocsim.json" \
      --dependency-module pathing="$OUT_DIR/60_pathing.prg.z64mod.json" \
      --dependency-relocsim pathing="$OUT_DIR/60_pathing.prg.z64mod.relocsim.json" >/dev/null
  elif [[ "$name" == "61_module_dependency_unload" ]]; then
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/math_core_dispatch.zag64 -o "$OUT_DIR/61_mathcore.prg" >/dev/null
    ./zig-out/bin/zag64c asm "$src" -o "$asm" \
      --dependency-module math_core="$OUT_DIR/61_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/61_mathcore.prg.z64mod.relocsim.json" >/dev/null
    ./zig-out/bin/zag64c compile "$src" -o "$cli_prg" \
      --dependency-module math_core="$OUT_DIR/61_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/61_mathcore.prg.z64mod.relocsim.json" >/dev/null
  elif [[ "$name" == "62_module_typed_dependency_call" ]]; then
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/math_core_dispatch.zag64 -o "$OUT_DIR/62_mathcore.prg" >/dev/null
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/pathing_dispatch.zag64 -o "$OUT_DIR/62_pathing.prg" >/dev/null
    ./zig-out/bin/zag64c asm "$src" -o "$asm" \
      --dependency-module math_core="$OUT_DIR/62_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/62_mathcore.prg.z64mod.relocsim.json" \
      --dependency-module pathing="$OUT_DIR/62_pathing.prg.z64mod.json" \
      --dependency-relocsim pathing="$OUT_DIR/62_pathing.prg.z64mod.relocsim.json" >/dev/null
    ./zig-out/bin/zag64c compile "$src" -o "$cli_prg" \
      --dependency-module math_core="$OUT_DIR/62_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/62_mathcore.prg.z64mod.relocsim.json" \
      --dependency-module pathing="$OUT_DIR/62_pathing.prg.z64mod.json" \
      --dependency-relocsim pathing="$OUT_DIR/62_pathing.prg.z64mod.relocsim.json" >/dev/null
  elif [[ "$name" == "63_module_typed_dependency_lifecycle" ]]; then
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/math_core_dispatch.zag64 -o "$OUT_DIR/63_mathcore.prg" >/dev/null
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/pathing_dispatch.zag64 -o "$OUT_DIR/63_pathing.prg" >/dev/null
    ./zig-out/bin/zag64c asm "$src" -o "$asm" \
      --dependency-module math_core="$OUT_DIR/63_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/63_mathcore.prg.z64mod.relocsim.json" \
      --dependency-module pathing="$OUT_DIR/63_pathing.prg.z64mod.json" \
      --dependency-relocsim pathing="$OUT_DIR/63_pathing.prg.z64mod.relocsim.json" >/dev/null
    ./zig-out/bin/zag64c compile "$src" -o "$cli_prg" \
      --dependency-module math_core="$OUT_DIR/63_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/63_mathcore.prg.z64mod.relocsim.json" \
      --dependency-module pathing="$OUT_DIR/63_pathing.prg.z64mod.json" \
      --dependency-relocsim pathing="$OUT_DIR/63_pathing.prg.z64mod.relocsim.json" >/dev/null
  elif [[ "$name" == "68_module_dependency_state_runtime" ]]; then
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/math_core_dispatch.zag64 -o "$OUT_DIR/68_mathcore.prg" >/dev/null
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/pathing_dispatch.zag64 -o "$OUT_DIR/68_pathing.prg" >/dev/null
    ./zig-out/bin/zag64c asm "$src" -o "$asm" \
      --dependency-module math_core="$OUT_DIR/68_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/68_mathcore.prg.z64mod.relocsim.json" \
      --dependency-module pathing="$OUT_DIR/68_pathing.prg.z64mod.json" \
      --dependency-relocsim pathing="$OUT_DIR/68_pathing.prg.z64mod.relocsim.json" >/dev/null
    ./zig-out/bin/zag64c compile "$src" -o "$cli_prg" \
      --dependency-module math_core="$OUT_DIR/68_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/68_mathcore.prg.z64mod.relocsim.json" \
      --dependency-module pathing="$OUT_DIR/68_pathing.prg.z64mod.json" \
      --dependency-relocsim pathing="$OUT_DIR/68_pathing.prg.z64mod.relocsim.json" >/dev/null
  elif [[ "$name" == "69_module_dependency_preload_policy" ]]; then
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/math_core_dispatch.zag64 -o "$OUT_DIR/69_mathcore.prg" >/dev/null
    ./zig-out/bin/zag64c asm "$src" -o "$asm" \
      --dependency-module math_core="$OUT_DIR/69_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/69_mathcore.prg.z64mod.relocsim.json" >/dev/null
    ./zig-out/bin/zag64c compile "$src" -o "$cli_prg" \
      --dependency-module math_core="$OUT_DIR/69_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/69_mathcore.prg.z64mod.relocsim.json" >/dev/null
  elif [[ "$name" == "70_module_dependency_on_demand_policy" ]]; then
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/math_core_dispatch.zag64 -o "$OUT_DIR/70_mathcore.prg" >/dev/null
    ./zig-out/bin/zag64c asm "$src" -o "$asm" \
      --dependency-module math_core="$OUT_DIR/70_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/70_mathcore.prg.z64mod.relocsim.json" >/dev/null
    ./zig-out/bin/zag64c compile "$src" -o "$cli_prg" \
      --dependency-module math_core="$OUT_DIR/70_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/70_mathcore.prg.z64mod.relocsim.json" >/dev/null
  elif [[ "$name" == "71_module_dependency_refcount" ]]; then
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/math_core_dispatch.zag64 -o "$OUT_DIR/71_mathcore.prg" >/dev/null
    ./zig-out/bin/zag64c asm "$src" -o "$asm" \
      --dependency-module math_core="$OUT_DIR/71_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/71_mathcore.prg.z64mod.relocsim.json" >/dev/null
    ./zig-out/bin/zag64c compile "$src" -o "$cli_prg" \
      --dependency-module math_core="$OUT_DIR/71_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/71_mathcore.prg.z64mod.relocsim.json" >/dev/null
  elif [[ "$name" == "73_module_dependency_graph_load" ]]; then
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/math_core_dispatch.zag64 -o "$OUT_DIR/73_mathcore.prg" >/dev/null
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/fixed_math_runtime.zag64 -o "$OUT_DIR/73_fixedmath.prg" >/dev/null
    ./zig-out/bin/zag64c asm "$src" -o "$asm" \
      --dependency-module math_core="$OUT_DIR/73_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/73_mathcore.prg.z64mod.relocsim.json" >/dev/null
    ./zig-out/bin/zag64c compile "$src" -o "$cli_prg" \
      --dependency-module math_core="$OUT_DIR/73_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/73_mathcore.prg.z64mod.relocsim.json" >/dev/null
  elif [[ "$name" == "74_module_dependency_graph_on_demand_policy" ]]; then
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/math_core_dispatch.zag64 -o "$OUT_DIR/74_mathcore.prg" >/dev/null
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/fixed_math_runtime.zag64 -o "$OUT_DIR/74_fixedmath.prg" >/dev/null
    ./zig-out/bin/zag64c asm "$src" -o "$asm" \
      --dependency-module math_core="$OUT_DIR/74_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/74_mathcore.prg.z64mod.relocsim.json" >/dev/null
    ./zig-out/bin/zag64c compile "$src" -o "$cli_prg" \
      --dependency-module math_core="$OUT_DIR/74_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/74_mathcore.prg.z64mod.relocsim.json" >/dev/null
  elif [[ "$name" == "75_module_dependency_graph_preload_policy" ]]; then
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/math_core_dispatch.zag64 -o "$OUT_DIR/75_mathcore.prg" >/dev/null
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/fixed_math_runtime.zag64 -o "$OUT_DIR/75_fixedmath.prg" >/dev/null
    ./zig-out/bin/zag64c asm "$src" -o "$asm" \
      --dependency-module math_core="$OUT_DIR/75_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/75_mathcore.prg.z64mod.relocsim.json" >/dev/null
    ./zig-out/bin/zag64c compile "$src" -o "$cli_prg" \
      --dependency-module math_core="$OUT_DIR/75_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/75_mathcore.prg.z64mod.relocsim.json" >/dev/null
  elif [[ "$name" == "76_module_typed_dependency_graph_lifecycle" ]]; then
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/math_core_dispatch.zag64 -o "$OUT_DIR/76_mathcore.prg" >/dev/null
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/fixed_math_runtime.zag64 -o "$OUT_DIR/76_fixedmath.prg" >/dev/null
    ./zig-out/bin/zag64c asm "$src" -o "$asm" \
      --dependency-module math_core="$OUT_DIR/76_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/76_mathcore.prg.z64mod.relocsim.json" >/dev/null
    ./zig-out/bin/zag64c compile "$src" -o "$cli_prg" \
      --dependency-module math_core="$OUT_DIR/76_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/76_mathcore.prg.z64mod.relocsim.json" >/dev/null
  elif [[ "$name" == "77_module_dependency_graph_acquire" ]]; then
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/math_core_dispatch.zag64 -o "$OUT_DIR/77_mathcore.prg" >/dev/null
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/fixed_math_runtime.zag64 -o "$OUT_DIR/77_fixedmath.prg" >/dev/null
    ./zig-out/bin/zag64c asm "$src" -o "$asm" \
      --dependency-module math_core="$OUT_DIR/77_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/77_mathcore.prg.z64mod.relocsim.json" >/dev/null
    ./zig-out/bin/zag64c compile "$src" -o "$cli_prg" \
      --dependency-module math_core="$OUT_DIR/77_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/77_mathcore.prg.z64mod.relocsim.json" >/dev/null
  elif [[ "$name" == "78_module_dependency_graph_release" ]]; then
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/math_core_dispatch.zag64 -o "$OUT_DIR/78_mathcore.prg" >/dev/null
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/fixed_math_runtime.zag64 -o "$OUT_DIR/78_fixedmath.prg" >/dev/null
    ./zig-out/bin/zag64c asm "$src" -o "$asm" \
      --dependency-module math_core="$OUT_DIR/78_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/78_mathcore.prg.z64mod.relocsim.json" >/dev/null
    ./zig-out/bin/zag64c compile "$src" -o "$cli_prg" \
      --dependency-module math_core="$OUT_DIR/78_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/78_mathcore.prg.z64mod.relocsim.json" >/dev/null
  elif [[ "$name" == "79_module_typed_dependency_graph_ownership" ]]; then
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/math_core_dispatch.zag64 -o "$OUT_DIR/79_mathcore.prg" >/dev/null
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/fixed_math_runtime.zag64 -o "$OUT_DIR/79_fixedmath.prg" >/dev/null
    ./zig-out/bin/zag64c asm "$src" -o "$asm" \
      --dependency-module math_core="$OUT_DIR/79_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/79_mathcore.prg.z64mod.relocsim.json" >/dev/null
    ./zig-out/bin/zag64c compile "$src" -o "$cli_prg" \
      --dependency-module math_core="$OUT_DIR/79_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/79_mathcore.prg.z64mod.relocsim.json" >/dev/null
  elif [[ "$name" == "80_module_graph_node_sidecars" ]]; then
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/math_core_dispatch.zag64 -o "$OUT_DIR/80_mathcore.prg" >/dev/null
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/fixed_math_runtime.zag64 -o "$OUT_DIR/80_fixedmath.prg" >/dev/null
    ./zig-out/bin/zag64c asm "$src" -o "$asm" \
      --dependency-module math_core="$OUT_DIR/80_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/80_mathcore.prg.z64mod.relocsim.json" \
      --dependency-module fixed_math="$OUT_DIR/80_fixedmath.prg.z64mod.json" \
      --dependency-relocsim fixed_math="$OUT_DIR/80_fixedmath.prg.z64mod.relocsim.json" >/dev/null
    ./zig-out/bin/zag64c compile "$src" -o "$cli_prg" \
      --dependency-module math_core="$OUT_DIR/80_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/80_mathcore.prg.z64mod.relocsim.json" \
      --dependency-module fixed_math="$OUT_DIR/80_fixedmath.prg.z64mod.json" \
      --dependency-relocsim fixed_math="$OUT_DIR/80_fixedmath.prg.z64mod.relocsim.json" >/dev/null
  elif [[ "$name" == "81_module_graph_node_call" ]]; then
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/math_core_dispatch.zag64 -o "$OUT_DIR/81_mathcore.prg" >/dev/null
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/fixed_math_runtime.zag64 -o "$OUT_DIR/81_fixedmath.prg" >/dev/null
    ./zig-out/bin/zag64c asm "$src" -o "$asm" \
      --dependency-module math_core="$OUT_DIR/81_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/81_mathcore.prg.z64mod.relocsim.json" \
      --dependency-module fixed_math="$OUT_DIR/81_fixedmath.prg.z64mod.json" \
      --dependency-relocsim fixed_math="$OUT_DIR/81_fixedmath.prg.z64mod.relocsim.json" >/dev/null
    ./zig-out/bin/zag64c compile "$src" -o "$cli_prg" \
      --dependency-module math_core="$OUT_DIR/81_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/81_mathcore.prg.z64mod.relocsim.json" \
      --dependency-module fixed_math="$OUT_DIR/81_fixedmath.prg.z64mod.json" \
      --dependency-relocsim fixed_math="$OUT_DIR/81_fixedmath.prg.z64mod.relocsim.json" >/dev/null
  elif [[ "$name" == "82_module_typed_graph_node_binding" ]]; then
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/math_core_dispatch.zag64 -o "$OUT_DIR/82_mathcore.prg" >/dev/null
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/fixed_math_runtime.zag64 -o "$OUT_DIR/82_fixedmath.prg" >/dev/null
    ./zig-out/bin/zag64c asm "$src" -o "$asm" \
      --dependency-module math_core="$OUT_DIR/82_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/82_mathcore.prg.z64mod.relocsim.json" \
      --dependency-module fixed_math="$OUT_DIR/82_fixedmath.prg.z64mod.json" \
      --dependency-relocsim fixed_math="$OUT_DIR/82_fixedmath.prg.z64mod.relocsim.json" >/dev/null
    ./zig-out/bin/zag64c compile "$src" -o "$cli_prg" \
      --dependency-module math_core="$OUT_DIR/82_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/82_mathcore.prg.z64mod.relocsim.json" \
      --dependency-module fixed_math="$OUT_DIR/82_fixedmath.prg.z64mod.json" \
      --dependency-relocsim fixed_math="$OUT_DIR/82_fixedmath.prg.z64mod.relocsim.json" >/dev/null
  elif [[ "$name" == "84_module_multi_window_dispatch" ]]; then
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/math_core_dispatch.zag64 -o "$OUT_DIR/84_mathcore.prg" >/dev/null
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/fixed_math_runtime.zag64 -o "$OUT_DIR/84_fixedmath.prg" >/dev/null
    ./zig-out/bin/zag64c asm "$src" -o "$asm" \
      --dependency-module math_core="$OUT_DIR/84_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/84_mathcore.prg.z64mod.relocsim.json" \
      --dependency-module fixed_math="$OUT_DIR/84_fixedmath.prg.z64mod.json" \
      --dependency-relocsim fixed_math="$OUT_DIR/84_fixedmath.prg.z64mod.relocsim.json" >/dev/null
    ./zig-out/bin/zag64c compile "$src" -o "$cli_prg" \
      --dependency-module math_core="$OUT_DIR/84_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/84_mathcore.prg.z64mod.relocsim.json" \
      --dependency-module fixed_math="$OUT_DIR/84_fixedmath.prg.z64mod.json" \
      --dependency-relocsim fixed_math="$OUT_DIR/84_fixedmath.prg.z64mod.relocsim.json" >/dev/null
  elif [[ "$name" == "85_module_typed_multi_window_binding" ]]; then
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/math_core_dispatch.zag64 -o "$OUT_DIR/85_mathcore.prg" >/dev/null
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/fixed_math_runtime.zag64 -o "$OUT_DIR/85_fixedmath.prg" >/dev/null
    ./zig-out/bin/zag64c asm "$src" -o "$asm" \
      --dependency-module math_core="$OUT_DIR/85_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/85_mathcore.prg.z64mod.relocsim.json" \
      --dependency-module fixed_math="$OUT_DIR/85_fixedmath.prg.z64mod.json" \
      --dependency-relocsim fixed_math="$OUT_DIR/85_fixedmath.prg.z64mod.relocsim.json" >/dev/null
    ./zig-out/bin/zag64c compile "$src" -o "$cli_prg" \
      --dependency-module math_core="$OUT_DIR/85_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/85_mathcore.prg.z64mod.relocsim.json" \
      --dependency-module fixed_math="$OUT_DIR/85_fixedmath.prg.z64mod.json" \
      --dependency-relocsim fixed_math="$OUT_DIR/85_fixedmath.prg.z64mod.relocsim.json" >/dev/null
  elif [[ "$name" == "88_module_typed_basic_bank_window" ]]; then
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/math_core_dispatch.zag64 -o "$OUT_DIR/88_mathcore.prg" >/dev/null
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/fixed_math_runtime.zag64 -o "$OUT_DIR/88_fixedmath.prg" >/dev/null
    ./zig-out/bin/zag64c asm "$src" -o "$asm" \
      --dependency-module math_core="$OUT_DIR/88_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/88_mathcore.prg.z64mod.relocsim.json" \
      --dependency-module fixed_math="$OUT_DIR/88_fixedmath.prg.z64mod.json" \
      --dependency-relocsim fixed_math="$OUT_DIR/88_fixedmath.prg.z64mod.relocsim.json" >/dev/null
    ./zig-out/bin/zag64c compile "$src" -o "$cli_prg" \
      --dependency-module math_core="$OUT_DIR/88_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/88_mathcore.prg.z64mod.relocsim.json" \
      --dependency-module fixed_math="$OUT_DIR/88_fixedmath.prg.z64mod.json" \
      --dependency-relocsim fixed_math="$OUT_DIR/88_fixedmath.prg.z64mod.relocsim.json" >/dev/null
  elif [[ "$name" == "91_module_typed_kernal_bank_window" ]]; then
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/math_core_dispatch.zag64 -o "$OUT_DIR/91_mathcore.prg" >/dev/null
    ./zig-out/bin/zag64c compile tests/fixtures/emu/modules/fixed_math_runtime.zag64 -o "$OUT_DIR/91_fixedmath.prg" >/dev/null
    ./zig-out/bin/zag64c asm "$src" -o "$asm" \
      --dependency-module math_core="$OUT_DIR/91_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/91_mathcore.prg.z64mod.relocsim.json" \
      --dependency-module fixed_math="$OUT_DIR/91_fixedmath.prg.z64mod.json" \
      --dependency-relocsim fixed_math="$OUT_DIR/91_fixedmath.prg.z64mod.relocsim.json" >/dev/null
    ./zig-out/bin/zag64c compile "$src" -o "$cli_prg" \
      --dependency-module math_core="$OUT_DIR/91_mathcore.prg.z64mod.json" \
      --dependency-relocsim math_core="$OUT_DIR/91_mathcore.prg.z64mod.relocsim.json" \
      --dependency-module fixed_math="$OUT_DIR/91_fixedmath.prg.z64mod.json" \
      --dependency-relocsim fixed_math="$OUT_DIR/91_fixedmath.prg.z64mod.relocsim.json" >/dev/null
  else
    ./zig-out/bin/zag64c asm "$src" -o "$asm" >/dev/null
    ./zig-out/bin/zag64c compile "$src" -o "$cli_prg" >/dev/null
  fi
  check_contains "$asm" "; zag64_section_begin owner=function:main kind=code lifetime=static address=near"
  check_contains "$map" '"format": "zag64-map"'
  check_contains "$map" '"owner": "function:main"'
  check_contains "$map" '"kind": "code"'
  if [[ "$name" != "31_stack_calls_stack_helper" && "$name" != "32_stack_recursive_border" ]]; then
    check_contains "$map" '"kind": "static_frame"'
  fi

  sed '/^; zag64_section_/d' "$asm" > "$stripped"
  "$TASS64" --m65xx --cbm-prg -o "$prg" "$asm" >/dev/null
  "$TASS64" --m65xx --cbm-prg -o "$stripped_prg" "$stripped" >/dev/null
  cmp -s "$cli_prg" "$prg"
  cmp -s "$prg" "$stripped_prg"
  checked=$((checked + 1))
done

check_contains "$OUT_DIR/03_functions.asm" "; zag64_section_begin owner=function:add8 kind=code lifetime=static address=near"
check_contains "$OUT_DIR/03_functions.asm" "; zag64_section_begin owner=function:add8 kind=static_frame lifetime=static address=near"
check_contains "$OUT_DIR/03_functions.asm" "; zag64_section_begin owner=compiler kind=scratch lifetime=static address=near"
check_contains "$OUT_DIR/06_module_main.cli.prg.z64map.json" '"owner": "function:math_add8"'
check_contains "$OUT_DIR/06_module_main.cli.prg.z64map.json" '"owner": "function:math_isEqual8"'
check_contains "$OUT_DIR/11_strings_petscii.asm" "; zag64_section_begin owner=runtime kind=data lifetime=static address=near"
check_contains "$OUT_DIR/11_strings_petscii.asm" "; zag64_section_begin owner=module:main kind=rodata lifetime=static address=near"
check_contains "$OUT_DIR/11_strings_petscii.asm" "zag64_str_greeting:"
check_contains "$OUT_DIR/18_switch_dispatch.asm" "; zag64_section_begin owner=compiler kind=scratch lifetime=static address=near"
check_contains "$OUT_DIR/module_rodata_main.asm" "; zag64_section_begin owner=module:assets kind=rodata lifetime=static address=near"
check_contains "$OUT_DIR/module_rodata_main.asm" "; zag64_section_begin owner=module:main kind=rodata lifetime=static address=near"
check_contains "$OUT_DIR/module_rodata_main.cli.prg.z64map.json" '"owner": "module:assets"'
check_contains "$OUT_DIR/module_rodata_main.cli.prg.z64map.json" '"owner": "module:main"'
check_contains "$OUT_DIR/29_module_rodata_assets.asm" "; zag64_section_begin owner=module:assets kind=rodata lifetime=static address=near"
check_contains "$OUT_DIR/29_module_rodata_assets.asm" "zag64_str_assets_title:"
check_contains "$OUT_DIR/29_module_rodata_assets.asm" "zag64_arr_assets_values:"
check_contains "$OUT_DIR/29_module_rodata_assets.cli.prg.z64map.json" '"owner": "module:assets"'
check_contains "$OUT_DIR/function_params_locals.asm" "; zag64_section_begin owner=compiler kind=scratch lifetime=static address=near"
check_contains "$OUT_DIR/28_static_calls_stack_helper.asm" "; zag64_section_begin owner=function:borderFrom kind=code lifetime=static address=near"
if grep -Fq "; zag64_section_begin owner=function:borderFrom kind=static_frame" "$OUT_DIR/28_static_calls_stack_helper.asm"; then
  echo "stack helper unexpectedly emitted a static_frame marker" >&2
  exit 1
fi
check_contains "$OUT_DIR/30_stack_main_calls_static_helper.asm" "; zag64_section_begin owner=function:borderFrom kind=static_frame lifetime=static address=near"
if grep -Fq "; zag64_section_begin owner=function:main kind=static_frame" "$OUT_DIR/30_stack_main_calls_static_helper.asm"; then
  echo "stack main unexpectedly emitted a static_frame marker" >&2
  exit 1
fi
check_contains "$OUT_DIR/31_stack_calls_stack_helper.asm" "; zag64_section_begin owner=function:borderFrom kind=code lifetime=static address=near"
if grep -Fq "; zag64_section_begin owner=function:borderFrom kind=static_frame" "$OUT_DIR/31_stack_calls_stack_helper.asm"; then
  echo "stack-to-stack helper unexpectedly emitted a static_frame marker" >&2
  exit 1
fi
if grep -Fq "; zag64_section_begin owner=function:main kind=static_frame" "$OUT_DIR/31_stack_calls_stack_helper.asm"; then
  echo "stack-to-stack main unexpectedly emitted a static_frame marker" >&2
  exit 1
fi
if grep -Fq '"kind": "static_frame"' "$OUT_DIR/31_stack_calls_stack_helper.cli.prg.z64map.json"; then
  echo "stack-to-stack demo unexpectedly emitted a static_frame map section" >&2
  exit 1
fi
check_contains "$OUT_DIR/32_stack_recursive_border.asm" "; zag64_section_begin owner=function:borderFrom kind=code lifetime=static address=near"
check_contains "$OUT_DIR/32_stack_recursive_border.asm" "zag64_stack_overflow_trap:"
if grep -Fq "; zag64_section_begin owner=function:borderFrom kind=static_frame" "$OUT_DIR/32_stack_recursive_border.asm"; then
  echo "recursive stack helper unexpectedly emitted a static_frame marker" >&2
  exit 1
fi
if grep -Fq "; zag64_section_begin owner=function:main kind=static_frame" "$OUT_DIR/32_stack_recursive_border.asm"; then
  echo "recursive stack main unexpectedly emitted a static_frame marker" >&2
  exit 1
fi
if grep -Fq '"kind": "static_frame"' "$OUT_DIR/32_stack_recursive_border.cli.prg.z64map.json"; then
  echo "recursive stack demo unexpectedly emitted a static_frame map section" >&2
  exit 1
fi
check_contains "$OUT_DIR/33_reu_copy_smoke.asm" "; zag64_section_begin owner=runtime kind=code lifetime=static address=near"
check_contains "$OUT_DIR/33_reu_copy_smoke.asm" "zag64_reu_copy_c64_to_reu:"
check_contains "$OUT_DIR/33_reu_copy_smoke.asm" "zag64_reu_copy_reu_to_c64:"
check_contains "$OUT_DIR/33_reu_copy_smoke.asm" "zag64_reu_compare:"
check_contains "$OUT_DIR/33_reu_copy_smoke.cli.prg.z64map.json" '"owner": "runtime"'
check_contains "$OUT_DIR/33_reu_copy_smoke.cli.prg.z64map.json" '"kind": "code"'
check_contains "$OUT_DIR/34_near_heap_arena.asm" "; zag64_section_begin owner=runtime kind=code lifetime=static address=near"
check_contains "$OUT_DIR/34_near_heap_arena.asm" "; zag64_section_begin owner=runtime kind=data lifetime=static address=near"
check_contains "$OUT_DIR/34_near_heap_arena.asm" "zag64_heap_main_alloc_bytes:"
check_contains "$OUT_DIR/34_near_heap_arena.asm" "zag64_heap_main_cursor:"
check_contains "$OUT_DIR/34_near_heap_arena.cli.prg.z64map.json" '"owner": "runtime"'
check_contains "$OUT_DIR/34_near_heap_arena.cli.prg.z64map.json" '"kind": "data"'
check_contains "$OUT_DIR/35_fixed_heap_blocks.asm" "; zag64_section_begin owner=runtime kind=code lifetime=static address=near"
check_contains "$OUT_DIR/35_fixed_heap_blocks.asm" "; zag64_section_begin owner=runtime kind=data lifetime=static address=near"
check_contains "$OUT_DIR/35_fixed_heap_blocks.asm" "zag64_heap_sprites_alloc_bytes:"
check_contains "$OUT_DIR/35_fixed_heap_blocks.asm" "zag64_heap_sprites_free:"
check_contains "$OUT_DIR/35_fixed_heap_blocks.asm" "zag64_heap_sprites_free_head:"
check_contains "$OUT_DIR/35_fixed_heap_blocks.cli.prg.z64map.json" '"owner": "runtime"'
check_contains "$OUT_DIR/35_fixed_heap_blocks.cli.prg.z64map.json" '"kind": "data"'
check_contains "$OUT_DIR/36_far_reu_arena.asm" "; zag64_section_begin owner=runtime kind=code lifetime=static address=near"
check_contains "$OUT_DIR/36_far_reu_arena.asm" "; zag64_section_begin owner=runtime kind=data lifetime=static address=near"
check_contains "$OUT_DIR/36_far_reu_arena.asm" "zag64_reu_heap_assets_alloc_bytes:"
check_contains "$OUT_DIR/36_far_reu_arena.asm" "zag64_reu_heap_assets_cursor:"
check_contains "$OUT_DIR/36_far_reu_arena.asm" "zag64_reu_copy_c64_to_reu:"
check_contains "$OUT_DIR/36_far_reu_arena.asm" "zag64_reu_copy_reu_to_c64:"
check_contains "$OUT_DIR/36_far_reu_arena.cli.prg.z64map.json" '"owner": "runtime"'
check_contains "$OUT_DIR/36_far_reu_arena.cli.prg.z64map.json" '"kind": "data"'
check_contains "$OUT_DIR/37_far_reu_struct_view.asm" "; zag64_section_begin owner=runtime kind=code lifetime=static address=near"
check_contains "$OUT_DIR/37_far_reu_struct_view.asm" "; zag64_section_begin owner=runtime kind=data lifetime=static address=near"
check_contains "$OUT_DIR/37_far_reu_struct_view.asm" "zag64_reu_heap_assets_alloc_bytes:"
check_contains "$OUT_DIR/37_far_reu_struct_view.asm" "zag64_reu_view_offset:"
check_contains "$OUT_DIR/37_far_reu_struct_view.asm" "zag64_reu_view_record:"
check_contains "$OUT_DIR/37_far_reu_struct_view.asm" "zag64_reu_copy_c64_to_reu:"
check_contains "$OUT_DIR/37_far_reu_struct_view.asm" "zag64_reu_copy_reu_to_c64:"
check_contains "$OUT_DIR/37_far_reu_struct_view.cli.prg.z64map.json" '"owner": "runtime"'
check_contains "$OUT_DIR/37_far_reu_struct_view.cli.prg.z64map.json" '"kind": "data"'
check_contains "$OUT_DIR/38_far_reu_materialize_flush.asm" "; zag64_section_begin owner=runtime kind=code lifetime=static address=near"
check_contains "$OUT_DIR/38_far_reu_materialize_flush.asm" "; zag64_section_begin owner=runtime kind=data lifetime=static address=near"
check_contains "$OUT_DIR/38_far_reu_materialize_flush.asm" "zag64_heap_main_alloc_bytes:"
check_contains "$OUT_DIR/38_far_reu_materialize_flush.asm" "zag64_heap_main_reset:"
check_contains "$OUT_DIR/38_far_reu_materialize_flush.asm" "zag64_reu_view_record:"
check_contains "$OUT_DIR/38_far_reu_materialize_flush.asm" "zag64_reu_copy_c64_to_reu:"
check_contains "$OUT_DIR/38_far_reu_materialize_flush.asm" "zag64_reu_copy_reu_to_c64:"
check_contains "$OUT_DIR/38_far_reu_materialize_flush.cli.prg.z64map.json" '"owner": "runtime"'
check_contains "$OUT_DIR/38_far_reu_materialize_flush.cli.prg.z64map.json" '"kind": "data"'
check_contains "$OUT_DIR/39_far_reu_materialize_range.asm" "; zag64_section_begin owner=runtime kind=code lifetime=static address=near"
check_contains "$OUT_DIR/39_far_reu_materialize_range.asm" "; zag64_section_begin owner=runtime kind=data lifetime=static address=near"
check_contains "$OUT_DIR/39_far_reu_materialize_range.asm" "zag64_heap_main_alloc_bytes:"
check_contains "$OUT_DIR/39_far_reu_materialize_range.asm" "zag64_heap_main_reset:"
check_contains "$OUT_DIR/39_far_reu_materialize_range.asm" "zag64_reu_view_offset:"
check_contains "$OUT_DIR/39_far_reu_materialize_range.asm" "zag64_reu_view_record:"
check_contains "$OUT_DIR/39_far_reu_materialize_range.asm" "zag64_reu_copy_c64_to_reu:"
check_contains "$OUT_DIR/39_far_reu_materialize_range.asm" "zag64_reu_copy_reu_to_c64:"
check_contains "$OUT_DIR/39_far_reu_materialize_range.cli.prg.z64map.json" '"owner": "runtime"'
check_contains "$OUT_DIR/39_far_reu_materialize_range.cli.prg.z64map.json" '"kind": "data"'
check_contains "$OUT_DIR/40_module_metadata.cli.prg.z64mod.json" '"format": "zag64-module-metadata"'
check_contains "$OUT_DIR/40_module_metadata.cli.prg.z64mod.json" '"module_id": "enemy_ai"'
check_contains "$OUT_DIR/40_module_metadata.cli.prg.z64mod.json" '"label": "tick"'
check_contains "$OUT_DIR/40_module_metadata.cli.prg.z64mod.json" '"id": "math"'
check_contains "$OUT_DIR/40_module_metadata.cli.prg.z64mod.json" '"sections": ['
check_contains "$OUT_DIR/40_module_metadata.cli.prg.z64mod.json" '"relocations": []'
check_contains "$OUT_DIR/41_module_binary.cli.prg.z64mod.json" '"module_id": "enemy_bin"'
check_contains "$OUT_DIR/41_module_binary.cli.prg.z64mod.json" '"label": "tick"'
if [[ ! -f "$OUT_DIR/41_module_binary.cli.prg.z64mod" ]]; then
  echo "missing module binary sidecar for section marker fixture" >&2
  exit 1
fi
if [[ "$(LC_ALL=C head -c 4 "$OUT_DIR/41_module_binary.cli.prg.z64mod")" != "Z64M" ]]; then
  echo "module binary sidecar missing Z64M magic" >&2
  exit 1
fi
check_contains "$OUT_DIR/42_module_ordinals_relocs.asm" "zag64_module_reloc_"
check_contains "$OUT_DIR/42_module_ordinals_relocs.asm" "; zag64_relocation kind=abs16"
check_contains "$OUT_DIR/42_module_ordinals_relocs.cli.prg.z64mod.json" '"module_id": "enemy_relocs"'
check_contains "$OUT_DIR/42_module_ordinals_relocs.cli.prg.z64mod.json" '"name": "tick", "ordinal": 0'
check_contains "$OUT_DIR/42_module_ordinals_relocs.cli.prg.z64mod.json" '"name": "score", "ordinal": 1'
check_contains "$OUT_DIR/42_module_ordinals_relocs.cli.prg.z64mod.json" '"kind": "abs16"'
check_contains "$OUT_DIR/42_module_ordinals_relocs.cli.prg.z64mod.json" '"target": "bump"'
if [[ ! -f "$OUT_DIR/42_module_ordinals_relocs.cli.prg.z64mod" ]]; then
  echo "missing module ordinal/relocation binary sidecar" >&2
  exit 1
fi
check_contains "$OUT_DIR/43_module_rodata_relocs.asm" "zag64_module_reloc_"
check_contains "$OUT_DIR/43_module_rodata_relocs.asm" "; zag64_relocation kind=hi8"
check_contains "$OUT_DIR/43_module_rodata_relocs.asm" "; zag64_relocation kind=lo8"
check_contains "$OUT_DIR/43_module_rodata_relocs.asm" "target=zag64_arr_reloc_table addend=1"
check_contains "$OUT_DIR/43_module_rodata_relocs.cli.prg.z64mod.json" '"module_id": "enemy_rodata_relocs"'
check_contains "$OUT_DIR/43_module_rodata_relocs.cli.prg.z64mod.json" '"name": "table_ptr", "ordinal": 0'
check_contains "$OUT_DIR/43_module_rodata_relocs.cli.prg.z64mod.json" '"name": "bias", "ordinal": 1'
check_contains "$OUT_DIR/43_module_rodata_relocs.cli.prg.z64mod.json" '"kind": "hi8"'
check_contains "$OUT_DIR/43_module_rodata_relocs.cli.prg.z64mod.json" '"kind": "lo8"'
check_contains "$OUT_DIR/43_module_rodata_relocs.cli.prg.z64mod.json" '"target": "zag64_arr_reloc_table"'
if [[ ! -f "$OUT_DIR/43_module_rodata_relocs.cli.prg.z64mod" ]]; then
  echo "missing module rodata relocation binary sidecar" >&2
  exit 1
fi
check_contains "$OUT_DIR/44_module_loader_window.cli.prg.z64mod.json" '"module_id": "enemy_window"'
check_contains "$OUT_DIR/44_module_loader_window.cli.prg.z64mod.json" '"loader": {'
check_contains "$OUT_DIR/44_module_loader_window.cli.prg.z64mod.json" '"load_window": { "addr": 40960, "size": 4096, "alignment": 256 }'
check_contains "$OUT_DIR/44_module_loader_window.cli.prg.z64mod.json" '"reu_cache": { "addr": 131072, "size": 65536, "alignment": 256 }'
if [[ ! -f "$OUT_DIR/44_module_loader_window.cli.prg.z64mod" ]]; then
  echo "missing module loader binary sidecar" >&2
  exit 1
fi
check_contains "$OUT_DIR/44_module_loader_window.cli.prg.z64mod.relocsim.json" '"format": "zag64-module-relocation-sim"'
check_contains "$OUT_DIR/44_module_loader_window.cli.prg.z64mod.relocsim.json" '"applied_relocations": []'
check_contains "$OUT_DIR/45_module_relocation_sim.asm" "; zag64_relocation kind=abs16"
check_contains "$OUT_DIR/45_module_relocation_sim.asm" "; zag64_relocation kind=hi8"
check_contains "$OUT_DIR/45_module_relocation_sim.asm" "; zag64_relocation kind=lo8"
check_contains "$OUT_DIR/45_module_relocation_sim.cli.prg.z64mod.relocsim.json" '"module_id": "enemy_reloc_sim"'
check_contains "$OUT_DIR/45_module_relocation_sim.cli.prg.z64mod.relocsim.json" '"kind": "abs16"'
check_contains "$OUT_DIR/45_module_relocation_sim.cli.prg.z64mod.relocsim.json" '"kind": "hi8"'
check_contains "$OUT_DIR/45_module_relocation_sim.cli.prg.z64mod.relocsim.json" '"kind": "lo8"'
check_contains "$OUT_DIR/45_module_relocation_sim.cli.prg.z64mod.relocsim.json" '"target": "bump"'
check_contains "$OUT_DIR/45_module_relocation_sim.cli.prg.z64mod.relocsim.json" '"target": "zag64_arr_reloc_table"'
check_contains "$OUT_DIR/46_module_runtime_load_window.asm" "jsr zag64_module_load_current"
check_contains "$OUT_DIR/46_module_runtime_load_window.asm" "zag64_module_payload_jump_table:"
check_contains "$OUT_DIR/46_module_runtime_load_window.asm" "; zag64_section_begin owner=runtime kind=code"
check_contains "$OUT_DIR/46_module_runtime_load_window.asm" "; zag64_section_begin owner=runtime kind=data"
check_contains "$OUT_DIR/46_module_runtime_load_window.cli.prg.z64mod.relocsim.json" '"module_id": "enemy_runtime"'
check_contains "$OUT_DIR/46_module_runtime_load_window.cli.prg.z64mod.relocsim.json" '"load_window": { "addr": 49152, "size": 2048 }'
check_contains "$OUT_DIR/46_module_runtime_load_window.cli.prg.z64mod.relocsim.json" '"kind": "abs16"'
check_contains "$OUT_DIR/46_module_runtime_load_window.cli.prg.z64mod.relocsim.json" '"kind": "hi8"'
check_contains "$OUT_DIR/46_module_runtime_load_window.cli.prg.z64mod.relocsim.json" '"kind": "lo8"'
check_contains "$OUT_DIR/47_module_registry_state.asm" "jsr zag64_module_is_loaded_current"
check_contains "$OUT_DIR/47_module_registry_state.asm" "zag64_module_registry_loaded:"
check_contains "$OUT_DIR/47_module_registry_state.asm" "zag64_module_registry_refcount:"
check_contains "$OUT_DIR/47_module_registry_state.asm" "zag64_module_load_current_not_loaded:"
check_contains "$OUT_DIR/47_module_registry_state.asm" "; zag64_section_begin owner=runtime kind=data"
check_contains "$OUT_DIR/47_module_registry_state.cli.prg.z64mod.relocsim.json" '"module_id": "enemy_runtime"'
check_contains "$OUT_DIR/47_module_registry_state.cli.prg.z64mod.relocsim.json" '"kind": "abs16"'
check_contains "$OUT_DIR/47_module_registry_state.cli.prg.z64mod.relocsim.json" '"kind": "hi8"'
check_contains "$OUT_DIR/47_module_registry_state.cli.prg.z64mod.relocsim.json" '"kind": "lo8"'
check_contains "$OUT_DIR/48_module_unload_state.asm" "jsr zag64_module_unload_current"
check_contains "$OUT_DIR/48_module_unload_state.asm" "zag64_module_unload_current:"
check_contains "$OUT_DIR/48_module_unload_state.asm" "sta zag64_module_registry_loaded"
check_contains "$OUT_DIR/48_module_unload_state.asm" "sta zag64_module_registry_refcount"
check_contains "$OUT_DIR/48_module_unload_state.asm" "; zag64_section_begin owner=runtime kind=code"
check_contains "$OUT_DIR/48_module_unload_state.asm" "; zag64_section_begin owner=runtime kind=data"
check_contains "$OUT_DIR/48_module_unload_state.cli.prg.z64mod.relocsim.json" '"module_id": "enemy_runtime"'
check_contains "$OUT_DIR/48_module_unload_state.cli.prg.z64mod.relocsim.json" '"kind": "abs16"'
check_contains "$OUT_DIR/48_module_unload_state.cli.prg.z64mod.relocsim.json" '"kind": "hi8"'
check_contains "$OUT_DIR/48_module_unload_state.cli.prg.z64mod.relocsim.json" '"kind": "lo8"'
check_contains "$OUT_DIR/49_module_dynamic_call.asm" "jsr zag64_module_registry_jump_table+0"
check_contains "$OUT_DIR/49_module_dynamic_call.asm" "module_call_"
check_contains "$OUT_DIR/49_module_dynamic_call.asm" "zag64_module_registry_loaded"
check_contains "$OUT_DIR/49_module_dynamic_call.asm" "; zag64_section_begin owner=runtime kind=code"
check_contains "$OUT_DIR/49_module_dynamic_call.asm" "; zag64_section_begin owner=runtime kind=data"
check_contains "$OUT_DIR/49_module_dynamic_call.cli.prg.z64mod.relocsim.json" '"module_id": "enemy_runtime"'
check_contains "$OUT_DIR/50_module_disk_load.asm" "jsr zag64_module_load_from_disk_current"
check_contains "$OUT_DIR/50_module_disk_load.asm" "zag64_module_disk_filename:"
check_contains "$OUT_DIR/50_module_disk_load.asm" 'jsr $ffbd'
check_contains "$OUT_DIR/50_module_disk_load.asm" 'jsr $ffba'
check_contains "$OUT_DIR/50_module_disk_load.asm" 'jsr $ffd5'
check_contains "$OUT_DIR/50_module_disk_load.asm" "; zag64_section_begin owner=runtime kind=rodata"
check_contains "$OUT_DIR/51_module_disk_load_real.asm" "jsr zag64_module_load_from_disk_current"
check_contains "$OUT_DIR/51_module_disk_load_real.asm" "zag64_module_disk_filename:"
check_contains "$OUT_DIR/51_module_disk_load_real.asm" 'jsr $ffbd'
check_contains "$OUT_DIR/51_module_disk_load_real.asm" 'jsr $ffba'
check_contains "$OUT_DIR/51_module_disk_load_real.asm" 'jsr $ffd5'
check_contains "$OUT_DIR/51_module_disk_load_real.asm" "; zag64_section_begin owner=runtime kind=rodata"
check_contains "$OUT_DIR/52_module_preload_policy.asm" "zag64_module_preload_start:"
check_contains "$OUT_DIR/52_module_preload_policy.asm" "jsr zag64_module_load_from_disk_current"
check_contains "$OUT_DIR/52_module_preload_policy.asm" "zag64_module_disk_filename:"
check_contains "$OUT_DIR/52_module_preload_policy.asm" 'jsr $ffbd'
check_contains "$OUT_DIR/52_module_preload_policy.asm" 'jsr $ffba'
check_contains "$OUT_DIR/52_module_preload_policy.asm" 'jsr $ffd5'
check_contains "$OUT_DIR/52_module_preload_policy.asm" "; zag64_section_begin owner=runtime kind=code"
check_contains "$OUT_DIR/52_module_preload_policy.cli.prg.z64mod.json" '"policy": { "current": { "mode": "preload", "filename": "enemyrt" } }'
check_contains "$OUT_DIR/53_module_on_demand_policy.asm" "jsr zag64_module_load_from_disk_current"
check_contains "$OUT_DIR/53_module_on_demand_policy.asm" "module_call_"
check_contains "$OUT_DIR/53_module_on_demand_policy.asm" "zag64_module_disk_filename:"
check_contains "$OUT_DIR/53_module_on_demand_policy.asm" 'jsr $ffbd'
check_contains "$OUT_DIR/53_module_on_demand_policy.asm" 'jsr $ffba'
check_contains "$OUT_DIR/53_module_on_demand_policy.asm" 'jsr $ffd5'
check_contains "$OUT_DIR/53_module_on_demand_policy.asm" "; zag64_section_begin owner=runtime kind=code"
check_contains "$OUT_DIR/53_module_on_demand_policy.cli.prg.z64mod.json" '"policy": { "current": { "mode": "on_demand", "filename": "enemyrt" } }'
if grep -Fq "zag64_module_preload_start:" "$OUT_DIR/53_module_on_demand_policy.asm"; then
  echo "on-demand policy unexpectedly emitted startup preload" >&2
  exit 1
fi
check_contains "$OUT_DIR/54_module_dependency_metadata.cli.prg.z64mod.json" '"module_id": "enemy_deps"'
check_contains "$OUT_DIR/54_module_dependency_metadata.cli.prg.z64mod.json" '"ordinal": 0, "id": "math_core"'
check_contains "$OUT_DIR/54_module_dependency_metadata.cli.prg.z64mod.json" '"ordinal": 1, "id": "pathing"'
check_contains "$OUT_DIR/55_module_registry_plan.cli.prg.z64mod.json" '"module_id": "enemy_registry"'
check_contains "$OUT_DIR/55_module_registry_plan.cli.prg.z64mod.json" '"registry": {'
check_contains "$OUT_DIR/55_module_registry_plan.cli.prg.z64mod.json" '"capacity": 3'
check_contains "$OUT_DIR/55_module_registry_plan.cli.prg.z64mod.json" '"ordinal": 0, "id": "enemy_registry", "role": "current"'
check_contains "$OUT_DIR/55_module_registry_plan.cli.prg.z64mod.json" '"ordinal": 1, "id": "math_core", "role": "dependency", "dependency_ordinal": 0'
check_contains "$OUT_DIR/55_module_registry_plan.cli.prg.z64mod.json" '"ordinal": 2, "id": "pathing", "role": "dependency", "dependency_ordinal": 1'
check_contains "$OUT_DIR/56_module_disk_reload_matrix.asm" "jsr zag64_module_load_from_disk_current"
check_contains "$OUT_DIR/56_module_disk_reload_matrix.asm" "jsr zag64_module_unload_current"
check_contains "$OUT_DIR/56_module_disk_reload_matrix.asm" "jsr zag64_module_is_loaded_current"
check_contains "$OUT_DIR/56_module_disk_reload_matrix.asm" "zag64_module_disk_filename:"
check_contains "$OUT_DIR/56_module_disk_reload_matrix.asm" 'jsr $ffd5'
check_contains "$OUT_DIR/56_module_disk_reload_matrix.asm" "; zag64_section_begin owner=runtime kind=code"
check_contains "$OUT_DIR/56_module_disk_reload_matrix.asm" "; zag64_section_begin owner=runtime kind=data"
check_contains "$OUT_DIR/56_module_disk_reload_matrix.asm" "; zag64_section_begin owner=runtime kind=rodata"
check_contains "$OUT_DIR/57_module_disk_manifest.cli.prg.z64mod.json" '"module_id": "enemy_manifest"'
check_contains "$OUT_DIR/57_module_disk_manifest.cli.prg.z64mod.json" '"disk_manifest": {'
check_contains "$OUT_DIR/57_module_disk_manifest.cli.prg.z64mod.json" '"ordinal": 0, "id": "enemy_manifest", "role": "current", "dependency_ordinal": null, "filename": "enemyrt", "cbm_filename": "ENEMYRT"'
check_contains "$OUT_DIR/57_module_disk_manifest.cli.prg.z64mod.json" '"ordinal": 1, "id": "math_core", "role": "dependency", "dependency_ordinal": 0, "filename": "mathcore", "cbm_filename": "MATHCORE"'
check_contains "$OUT_DIR/57_module_disk_manifest.cli.prg.z64mod.json" '"ordinal": 2, "id": "pathing", "role": "dependency", "dependency_ordinal": 1, "filename": "pathing", "cbm_filename": "PATHING"'
check_contains "$OUT_DIR/57_module_disk_manifest.cli.prg.z64mod.diskmanifest.json" '"format": "zag64-module-disk-manifest"'
check_contains "$OUT_DIR/57_module_disk_manifest.cli.prg.z64mod.diskmanifest.json" '"module_id": "enemy_manifest"'

check_contains "$OUT_DIR/58_module_registry_rows.asm" "zag64_module_registry_capacity = 3"
check_contains "$OUT_DIR/58_module_registry_rows.asm" "zag64_module_registry_entry_count = 3"
check_contains "$OUT_DIR/58_module_registry_rows.asm" "zag64_module_registry_row0_loaded:"
check_contains "$OUT_DIR/58_module_registry_rows.asm" "zag64_module_registry_loaded:"
check_contains "$OUT_DIR/58_module_registry_rows.asm" 'zag64_module_registry_row1_reu_cache = $030800'
check_contains "$OUT_DIR/58_module_registry_rows.asm" 'zag64_module_registry_row2_reu_cache = $031000'
check_contains "$OUT_DIR/58_module_registry_rows.asm" "lda zag64_module_registry_row1_loaded"
check_contains "$OUT_DIR/58_module_registry_rows.asm" "lda zag64_module_registry_row2_loaded"
check_contains "$OUT_DIR/58_module_registry_rows.cli.prg.z64mod.json" '"module_id": "enemy_rows"'
check_contains "$OUT_DIR/58_module_registry_rows.cli.prg.z64mod.json" '"ordinal": 1, "id": "math_core", "role": "dependency", "dependency_ordinal": 0'
check_contains "$OUT_DIR/58_module_registry_rows.cli.prg.z64mod.diskmanifest.json" '"module_id": "enemy_rows"'

check_contains "$OUT_DIR/59_module_dependency_disk_load.asm" "jsr zag64_module_load_dependency_row1"
check_contains "$OUT_DIR/59_module_dependency_disk_load.asm" "jsr zag64_module_load_dependency_row2"
check_contains "$OUT_DIR/59_module_dependency_disk_load.asm" "zag64_module_dependency_row1_filename:"
check_contains "$OUT_DIR/59_module_dependency_disk_load.asm" "zag64_module_dependency_row2_filename:"
check_contains "$OUT_DIR/59_module_dependency_disk_load.asm" 'zag64_module_registry_row1_reu_cache = $030800'
check_contains "$OUT_DIR/59_module_dependency_disk_load.asm" 'zag64_module_registry_row2_reu_cache = $031000'
check_contains "$OUT_DIR/59_module_dependency_disk_load.asm" "sta zag64_module_registry_row1_loaded"
check_contains "$OUT_DIR/59_module_dependency_disk_load.asm" "sta zag64_module_registry_row2_loaded"

check_contains "$OUT_DIR/60_module_dependency_call.asm" "zag64_module_registry_active_row:"
check_contains "$OUT_DIR/60_module_dependency_call.asm" "jsr zag64_module_load_dependency_row1"
check_contains "$OUT_DIR/60_module_dependency_call.asm" "jsr zag64_module_activate_dependency_row1"
check_contains "$OUT_DIR/60_module_dependency_call.asm" "jsr zag64_module_activate_dependency_row2"
check_contains "$OUT_DIR/60_module_dependency_call.asm" "jsr zag64_module_registry_jump_table+6"
check_contains "$OUT_DIR/60_module_dependency_call.asm" 'sta $c091'
check_contains "$OUT_DIR/60_module_dependency_call.cli.prg.z64map.json" '"owner": "runtime"'
check_contains "$OUT_DIR/61_module_dependency_unload.asm" "jsr zag64_module_unload_dependency_row1"
check_contains "$OUT_DIR/61_module_dependency_unload.asm" "zag64_module_unload_dependency_row1:"
check_contains "$OUT_DIR/61_module_dependency_unload.asm" "sta zag64_module_registry_row1_loaded"
check_contains "$OUT_DIR/61_module_dependency_unload.asm" "sta zag64_module_registry_row1_refcount"
check_contains "$OUT_DIR/61_module_dependency_unload.asm" "sta zag64_module_registry_active_row"
check_contains "$OUT_DIR/61_module_dependency_unload.cli.prg.z64map.json" '"owner": "runtime"'
check_contains "$OUT_DIR/62_module_typed_dependency_call.asm" "zag64_module_registry_active_row:"
check_contains "$OUT_DIR/62_module_typed_dependency_call.asm" "jsr zag64_module_load_dependency_row1"
check_contains "$OUT_DIR/62_module_typed_dependency_call.asm" "jsr zag64_module_activate_dependency_row1"
check_contains "$OUT_DIR/62_module_typed_dependency_call.asm" "jsr zag64_module_activate_dependency_row2"
check_contains "$OUT_DIR/62_module_typed_dependency_call.asm" "jsr zag64_module_registry_jump_table+6"
check_contains "$OUT_DIR/62_module_typed_dependency_call.asm" 'sta $c091'
check_contains "$OUT_DIR/62_module_typed_dependency_call.cli.prg.z64map.json" '"owner": "runtime"'
check_contains "$OUT_DIR/63_module_typed_dependency_lifecycle.asm" "jsr zag64_module_load_dependency_row1"
check_contains "$OUT_DIR/63_module_typed_dependency_lifecycle.asm" "jsr zag64_module_unload_dependency_row1"
check_contains "$OUT_DIR/63_module_typed_dependency_lifecycle.asm" "lda zag64_module_registry_row1_loaded"
check_contains "$OUT_DIR/63_module_typed_dependency_lifecycle.asm" "jsr zag64_module_activate_dependency_row1"
check_contains "$OUT_DIR/63_module_typed_dependency_lifecycle.asm" "jsr zag64_module_activate_dependency_row2"
check_contains "$OUT_DIR/63_module_typed_dependency_lifecycle.cli.prg.z64map.json" '"owner": "runtime"'
check_contains "$OUT_DIR/64_module_typed_current_binding.asm" "jsr zag64_module_load_current"
check_contains "$OUT_DIR/64_module_typed_current_binding.asm" "jsr zag64_module_load_from_disk_current"
check_contains "$OUT_DIR/64_module_typed_current_binding.asm" "jsr zag64_module_unload_current"
check_contains "$OUT_DIR/64_module_typed_current_binding.asm" "jsr zag64_module_registry_jump_table+0"
check_contains "$OUT_DIR/64_module_typed_current_binding.cli.prg.z64map.json" '"owner": "runtime"'
check_contains "$OUT_DIR/65_module_state_metadata.asm" "; zag64_section_begin owner=function:tick"
check_contains "$OUT_DIR/65_module_state_metadata.cli.prg.z64mod.json" '"state"'
check_contains "$OUT_DIR/65_module_state_metadata.cli.prg.z64mod.json" '"snapshot_reu_addr": 198656'
check_contains "$OUT_DIR/65_module_state_metadata.cli.prg.z64mod.json" '"offset": 256, "size": 2'
check_contains "$OUT_DIR/66_module_state_runtime.asm" "zag64_module_state_save_current:"
check_contains "$OUT_DIR/66_module_state_runtime.asm" "zag64_module_state_restore_current:"
check_contains "$OUT_DIR/66_module_state_runtime.asm" "zag64_module_state_current_saved:"
check_contains "$OUT_DIR/66_module_state_runtime.asm" "; zag64_section_begin owner=runtime kind=data"
check_contains "$OUT_DIR/66_module_state_runtime.cli.prg.z64mod.json" '"state"'
check_contains "$OUT_DIR/66_module_state_runtime.cli.prg.z64mod.json" '"snapshot_reu_addr": 198656'
check_contains "$OUT_DIR/67_module_dependency_state_metadata.asm" "; zag64_section_begin owner=function:tick"
check_contains "$OUT_DIR/67_module_dependency_state_metadata.cli.prg.z64mod.json" '"deps"'
check_contains "$OUT_DIR/67_module_dependency_state_metadata.cli.prg.z64mod.json" '"id": "math_core"'
check_contains "$OUT_DIR/67_module_dependency_state_metadata.cli.prg.z64mod.json" '"snapshot_reu_addr": 204800'
check_contains "$OUT_DIR/67_module_dependency_state_metadata.cli.prg.z64mod.json" '"id": "pathing"'
check_contains "$OUT_DIR/67_module_dependency_state_metadata.cli.prg.z64mod.json" '"snapshot_reu_addr": 206848'
check_contains "$OUT_DIR/68_module_dependency_state_runtime.asm" "zag64_module_state_save_active_dependency:"
check_contains "$OUT_DIR/68_module_dependency_state_runtime.asm" "zag64_module_state_restore_dependency_row1:"
check_contains "$OUT_DIR/68_module_dependency_state_runtime.asm" "zag64_module_state_restore_dependency_row2:"
check_contains "$OUT_DIR/68_module_dependency_state_runtime.asm" "zag64_module_state_dep1_saved:"
check_contains "$OUT_DIR/68_module_dependency_state_runtime.asm" "zag64_module_state_dep2_saved:"
check_contains "$OUT_DIR/68_module_dependency_state_runtime.asm" "; zag64_section_begin owner=runtime kind=data"
check_contains "$OUT_DIR/69_module_dependency_preload_policy.asm" "zag64_module_dependency_preload_start:"
check_contains "$OUT_DIR/69_module_dependency_preload_policy.asm" "jsr zag64_module_load_dependency_row1"
check_contains "$OUT_DIR/69_module_dependency_preload_policy.asm" "zag64_module_dependency_row1_filename:"
check_contains "$OUT_DIR/69_module_dependency_preload_policy.asm" "; zag64_section_begin owner=runtime kind=code"
check_contains "$OUT_DIR/70_module_dependency_on_demand_policy.asm" "lda zag64_module_registry_row1_loaded"
check_contains "$OUT_DIR/70_module_dependency_on_demand_policy.asm" "jsr zag64_module_load_dependency_row1"
check_contains "$OUT_DIR/70_module_dependency_on_demand_policy.asm" "jsr zag64_module_activate_dependency_row1"
check_contains "$OUT_DIR/70_module_dependency_on_demand_policy.asm" "zag64_module_dependency_row1_filename:"
check_contains "$OUT_DIR/70_module_dependency_on_demand_policy.asm" "; zag64_section_begin owner=runtime kind=code"
check_contains "$OUT_DIR/71_module_dependency_refcount.asm" "inc zag64_module_registry_row1_refcount"
check_contains "$OUT_DIR/71_module_dependency_refcount.asm" "dec zag64_module_registry_row1_refcount"
check_contains "$OUT_DIR/71_module_dependency_refcount.asm" 'cmp #$ff'
check_contains "$OUT_DIR/71_module_dependency_refcount.asm" "zag64_module_unload_dependency_row1_final_release:"
check_contains "$OUT_DIR/71_module_dependency_refcount.asm" "; zag64_section_begin owner=runtime kind=code"
check_contains "$OUT_DIR/72_module_dependency_graph_metadata.cli.prg.z64mod.json" '"dependency_graph"'
check_contains "$OUT_DIR/72_module_dependency_graph_metadata.cli.prg.z64mod.json" '"row": 3, "id": "fixed_math", "role": "transitive"'
check_contains "$OUT_DIR/72_module_dependency_graph_metadata.cli.prg.z64mod.diskmanifest.json" '"ordinal": 3, "id": "fixed_math", "role": "transitive"'
check_contains "$OUT_DIR/73_module_dependency_graph_load.asm" "jsr zag64_module_load_dependency_row3"
check_contains "$OUT_DIR/73_module_dependency_graph_load.asm" "jsr zag64_module_load_dependency_row1"
check_contains "$OUT_DIR/73_module_dependency_graph_load.asm" "jsr zag64_module_unload_dependency_row3"
check_contains "$OUT_DIR/73_module_dependency_graph_load.asm" 'zag64_module_registry_row3_reu_cache = $031800'
check_contains "$OUT_DIR/73_module_dependency_graph_load.asm" "; zag64_section_begin owner=runtime kind=code"
check_contains "$OUT_DIR/74_module_dependency_graph_on_demand_policy.asm" "lda zag64_module_registry_row1_loaded"
check_contains "$OUT_DIR/74_module_dependency_graph_on_demand_policy.asm" "jsr zag64_module_load_dependency_row3"
check_contains "$OUT_DIR/74_module_dependency_graph_on_demand_policy.asm" "jsr zag64_module_load_dependency_row1"
check_contains "$OUT_DIR/74_module_dependency_graph_on_demand_policy.asm" "jsr zag64_module_activate_dependency_row1"
check_contains "$OUT_DIR/74_module_dependency_graph_on_demand_policy.cli.prg.z64mod.json" '"graph": true'
check_contains "$OUT_DIR/74_module_dependency_graph_on_demand_policy.asm" "; zag64_section_begin owner=runtime kind=code"
check_contains "$OUT_DIR/75_module_dependency_graph_preload_policy.asm" "zag64_module_dependency_preload_start:"
check_contains "$OUT_DIR/75_module_dependency_graph_preload_policy.asm" "jsr zag64_module_load_dependency_row3"
check_contains "$OUT_DIR/75_module_dependency_graph_preload_policy.asm" "jsr zag64_module_load_dependency_row1"
check_contains "$OUT_DIR/75_module_dependency_graph_preload_policy.asm" "jsr zag64_module_activate_dependency_row1"
check_contains "$OUT_DIR/75_module_dependency_graph_preload_policy.cli.prg.z64mod.json" '"graph": true'
check_contains "$OUT_DIR/75_module_dependency_graph_preload_policy.asm" "; zag64_section_begin owner=runtime kind=code"
check_contains "$OUT_DIR/76_module_typed_dependency_graph_lifecycle.asm" "jsr zag64_module_load_dependency_row3"
check_contains "$OUT_DIR/76_module_typed_dependency_graph_lifecycle.asm" "jsr zag64_module_load_dependency_row1"
check_contains "$OUT_DIR/76_module_typed_dependency_graph_lifecycle.asm" "jsr zag64_module_activate_dependency_row1"
check_contains "$OUT_DIR/76_module_typed_dependency_graph_lifecycle.asm" "; zag64_section_begin owner=runtime kind=code"
check_contains "$OUT_DIR/77_module_dependency_graph_acquire.asm" "jsr zag64_module_acquire_dependency_row3"
check_contains "$OUT_DIR/77_module_dependency_graph_acquire.asm" "jsr zag64_module_acquire_dependency_row1"
check_contains "$OUT_DIR/77_module_dependency_graph_acquire.asm" "; zag64_section_begin owner=runtime kind=code"
check_contains "$OUT_DIR/78_module_dependency_graph_release.asm" "jsr zag64_module_unload_dependency_row1"
check_contains "$OUT_DIR/78_module_dependency_graph_release.asm" "jsr zag64_module_unload_dependency_row3"
check_contains "$OUT_DIR/78_module_dependency_graph_release.asm" "; zag64_section_begin owner=runtime kind=code"
check_contains "$OUT_DIR/79_module_typed_dependency_graph_ownership.asm" "jsr zag64_module_acquire_dependency_row3"
check_contains "$OUT_DIR/79_module_typed_dependency_graph_ownership.asm" "jsr zag64_module_acquire_dependency_row1"
check_contains "$OUT_DIR/79_module_typed_dependency_graph_ownership.asm" "jsr zag64_module_unload_dependency_row1"
check_contains "$OUT_DIR/79_module_typed_dependency_graph_ownership.asm" "jsr zag64_module_unload_dependency_row3"
check_contains "$OUT_DIR/79_module_typed_dependency_graph_ownership.asm" "; zag64_section_begin owner=runtime kind=code"
check_contains "$OUT_DIR/80_module_graph_node_sidecars.asm" "tick:"
check_contains "$OUT_DIR/80_module_graph_node_sidecars.asm" "owner=function:tick"
check_contains "$OUT_DIR/80_module_graph_node_sidecars.cli.prg.z64mod.json" '"module_id": "enemy_graph_sidecars"'
check_contains "$OUT_DIR/80_module_graph_node_sidecars.cli.prg.z64mod.json" '"id": "fixed_math"'
check_contains "$OUT_DIR/81_module_graph_node_call.asm" "jsr zag64_module_activate_dependency_row3"
check_contains "$OUT_DIR/81_module_graph_node_call.asm" "zag64_module_activate_dependency_row3:"
check_contains "$OUT_DIR/81_module_graph_node_call.asm" "jsr zag64_module_registry_jump_table+0"
check_contains "$OUT_DIR/81_module_graph_node_call.asm" "; zag64_section_begin owner=runtime kind=code"
check_contains "$OUT_DIR/82_module_typed_graph_node_binding.asm" "jsr zag64_module_acquire_dependency_row3"
check_contains "$OUT_DIR/82_module_typed_graph_node_binding.asm" "jsr zag64_module_activate_dependency_row3"
check_contains "$OUT_DIR/82_module_typed_graph_node_binding.asm" "jsr zag64_module_registry_jump_table+0"
check_contains "$OUT_DIR/82_module_typed_graph_node_binding.asm" "; zag64_section_begin owner=runtime kind=code"
check_contains "$OUT_DIR/86_module_basic_bank_metadata.cli.prg.z64mod.json" '"name": "basic", "addr": 40960, "size": 2048, "alignment": 256, "bank": "ram_under_basic"'
check_contains "$OUT_DIR/86_module_basic_bank_metadata.cli.prg.z64mod.json" '"id": "math_core", "window": "basic", "row": 1'
check_contains "$OUT_DIR/87_module_current_basic_bank.asm" "zag64_module_bank_saved_port"
check_contains "$OUT_DIR/87_module_current_basic_bank.asm" 'and #$fe'
check_contains "$OUT_DIR/87_module_current_basic_bank.asm" 'jsr $a000'
check_contains "$OUT_DIR/87_module_current_basic_bank.cli.prg.z64mod.json" '"name": "main", "addr": 40960, "size": 2048, "alignment": 256, "bank": "ram_under_basic"'
check_contains "$OUT_DIR/90_module_current_kernal_bank.asm" "zag64_module_bank_saved_port"
check_contains "$OUT_DIR/90_module_current_kernal_bank.asm" 'php'
check_contains "$OUT_DIR/90_module_current_kernal_bank.asm" 'sei'
check_contains "$OUT_DIR/90_module_current_kernal_bank.asm" 'and #$fd'
check_contains "$OUT_DIR/90_module_current_kernal_bank.asm" 'plp'
check_contains "$OUT_DIR/90_module_current_kernal_bank.asm" 'jsr $e000'
check_contains "$OUT_DIR/90_module_current_kernal_bank.cli.prg.z64mod.json" '"name": "main", "addr": 57344, "size": 2048, "alignment": 256, "bank": "ram_under_kernal"'
check_contains "$OUT_DIR/88_module_typed_basic_bank_window.asm" "zag64_module_registry_active_row_basic:"
check_contains "$OUT_DIR/88_module_typed_basic_bank_window.asm" "zag64_module_bank_saved_port"
check_contains "$OUT_DIR/88_module_typed_basic_bank_window.asm" 'and #$fe'
check_contains "$OUT_DIR/88_module_typed_basic_bank_window.asm" 'jsr zag64_module_state_save_active_dependency_basic'
check_contains "$OUT_DIR/88_module_typed_basic_bank_window.asm" 'jsr $a000'
check_contains "$OUT_DIR/88_module_typed_basic_bank_window.asm" 'sta $a001'
check_contains "$OUT_DIR/88_module_typed_basic_bank_window.cli.prg.z64mod.json" '"name": "basic", "addr": 40960, "size": 2048, "alignment": 256, "bank": "ram_under_basic"'
check_contains "$OUT_DIR/91_module_typed_kernal_bank_window.asm" "zag64_module_registry_active_row_kernal:"
check_contains "$OUT_DIR/91_module_typed_kernal_bank_window.asm" "zag64_module_bank_saved_port"
check_contains "$OUT_DIR/91_module_typed_kernal_bank_window.asm" 'php'
check_contains "$OUT_DIR/91_module_typed_kernal_bank_window.asm" 'sei'
check_contains "$OUT_DIR/91_module_typed_kernal_bank_window.asm" 'and #$fd'
check_contains "$OUT_DIR/91_module_typed_kernal_bank_window.asm" 'plp'
check_contains "$OUT_DIR/91_module_typed_kernal_bank_window.asm" 'jsr zag64_module_state_save_active_dependency_kernal'
check_contains "$OUT_DIR/91_module_typed_kernal_bank_window.asm" 'jsr $e000'
check_contains "$OUT_DIR/91_module_typed_kernal_bank_window.asm" 'sta $e001'
check_contains "$OUT_DIR/91_module_typed_kernal_bank_window.cli.prg.z64mod.json" '"name": "kernal", "addr": 57344, "size": 2048, "alignment": 256, "bank": "ram_under_kernal"'
check_contains "$OUT_DIR/89_module_kernal_bank_metadata.cli.prg.z64mod.json" '"name": "kernal", "addr": 57344, "size": 4096, "alignment": 256, "bank": "ram_under_kernal"'
check_contains "$OUT_DIR/89_module_kernal_bank_metadata.cli.prg.z64mod.json" '"id": "math_core", "window": "kernal", "row": 1'

echo "section marker verification passed: $checked fixtures, PRG bytes identical after stripping section comments"
