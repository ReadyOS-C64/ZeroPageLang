# Implemented in R172: private arena local dead stores

Status: implemented and verified; actual primary nested savings are thirty
bytes / forty cycles per iteration, with 11.00% matrix cycle reduction.
See [PRIVATE_ARENA_STORES_R172.md](PRIVATE_ARENA_STORES_R172.md). The original
requirements below are retained as design history.

Continue the compiler optimization goal after the R171 static-store evidence is
frozen. Use the R171 compiler as the next immutable before pin. No new language
features, flags or memory-policy changes are needed.

The original primary nested stack output still has the same ten write-only
local stores as the improved static output:

| Source owner / local | Typed slot | Current fixed FP | Absolute bytes | Store pairs |
| --- | ---: | ---: | ---: | ---: |
| workload_update / delta | 4, width 2 | C800 | C804/C805 | 3 |
| workload_update / right | 8, width 2 | C800 | C808/C809 | 1 |
| workload_mix / adjusted | 4, width 2 | C80D | C811/C812 | 1 |

The update frame is eleven bytes and mix seven, with two saved-link bytes between
them: twenty allocated bytes, nineteen written, 256 reserved. Removing these ten
stores could save thirty bytes and forty cycles per iteration (428,160 cycles
in the primary matrix, about 11% of R171's stack nested total). These are
instruction-cost targets, not measured gains. Keep the live `left` local,
parameters, return buffers, links, compiler scratch and all allocations first.

R171 records effective-address bounds for all numerically proved memory accesses,
including ordinary external input RAM. Reuse this capability. It does not grant
private membership: `accesses[]` still specifically certifies SP/FP accesses.
Do not confuse a known numeric bound with a private source object.

Implementation requirements:

- Identify the actual code owner from real function sections and the source
  frame plan. Resolve a plain numeric STA/STX/STY to an actual local slot using
  the per-instruction FP certificate. Begin with singleton FP values and full
  scalar widths. A compiler-looking absolute address alone is insufficient.
  Unknown/mixed caller FP, exports, source arena/image/physical observers,
  placement, modules/DLLs, recursion and unproved effects retain fallback.
- Audit all retained memory reads and RMW footprints against the complete local
  byte range. Use direct symbolic identities or the closed interpreter's real
  numeric bounds. Unknown/unvisited indirect/indexed accesses decline. Start
  with a global physical read exclusion; lifetime-sensitive aliasing can come
  later. Private callers at prefixes zero/four and all exported arbitrary
  prefixes must remain source-valid and fully checked.
- Retain all CPU producers, A/X/Y/status effects and code/source label order.
  Recompute the proof for the actual immutable input. Final branch/layout checks
  follow any store deletion. Preserve every interface and allocation initially.
- R171 before-images already have static virtual-assignment comments. The next
  verifier must support existing virtual assignments in both phases as well as
  newly elided arena writes. Annotate both images and preserve logical events;
  do not assume every before assignment is still a physical store. Unchanged
  static images also remain explicit byte-identity controls.
- Extend assignment comments/verification with source owner, local slot offset,
  width and arena kind. Resolve each virtual assignment against the actual
  active source frame and activation. Old real writes and new register values
  must yield identical source write events, initialized local values at return,
  declared results, raw callee entry/exit registers/flags and caller prefixes.
  Compare unselected source bytes physically, exactly as before.
- The verifier must distinguish zero-byte marker events bypassed by a control
  target from ordinary fallthrough, as R171's branch-edge probe does. Process a
  return's virtual writes before its logical-value snapshot. Keep corruption
  controls that fail despite matching final results/registers/I/O.
- Track a precise last writer / logical assignment for allowed final inactive
  arena differences. An old actual write must belong to the certified source
  local/activation, with the new virtual value equal. Parameter/link/caller and
  untouched bytes remain exact. Do not widen the existing inactive-frame mask
  or mark virtual writes as actual target RAM writes.
- Count actual written software high-water separately from allocated/reserved
  capacity and logical source coverage. Mix's last physical local byte is
  C812; avoiding those stores may lower written high-water without shrinking
  its frame. Claim only measured results.
- A dynamic read checker must distinguish architectural reads from 6502 dummy
  bus reads. Plain indexed stores can issue a discarded RAM read; wrong-page
  reads can also differ from the effective address. Preserve all I/O effects;
  ordinary dummy RAM reads do not themselves make an unread source value live.
  R171's stricter bus read check passes its selected static workloads, but do
  not assume it generalizes to all arena addressing modes.

Verification should preserve all original fourteen calling profiles, the saved
344-image corpus and original 321-program baseline. Use seven-style focused
units plus Peddle source/frame/value tests, exact-fit/overflow placements and
public controls. Archive every compiler/source/proof hash, branch-page tradeoff,
RAM/ZP/hardware/software metric and host cost. Run focused VICE after fast gates.

Subsequent targets: reclaim storage of already-proved write-only static locals
(current primary nested leaves six reserved bytes), then arena frame/link
pruning with ownership-aware verification. Known arithmetic operands, branch
outcomes and effect summaries for specific harmless C64 operations can broaden
useful applications. Avoid replacing these body targets with only setup savings.
