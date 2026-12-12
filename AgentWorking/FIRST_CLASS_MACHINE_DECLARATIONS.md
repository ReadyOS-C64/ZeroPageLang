# First-class machine declarations

`callconv` and `linksection` reuse the pinned Zig grammar. The preparser masks the root machine declarations in a same-length buffer, leaving ordinary code and DLL prototypes for Zig validation. ZeroPage then uses the original tokens to parse the closed machine grammar. No vendored Zig source changed.

The parser normalizes the new syntax to existing compiler records. This preserves frame-layout rules, explicit ABI roots, deterministic DLL ordinals, module runtime ownership, named memory claims, and the backend’s generated ROM gateways. The legacy configuration forms remain accepted for existing sources. Examples now use the declaration forms. The near allocations in demos 34 and 35 cover the standard RAM arena and fixed-block pool, and demos 36–39 cover REU arenas and explicit write-back.

Demos 44 and 45 used a legacy numeric window at `$A000` with ordinary visibility. They now use `$8000` for ordinary RAM. Their PRGs remain byte-identical. Their load-window metadata and simulated relocation addresses reflect the new address. Dedicated BASIC and KERNAL examples retain their banked windows.

The baseline compiler, source snapshot, and target artifacts are in `build/first-class-syntax-baseline/`. The final compiler and isolated target artifacts are in `build/first-class-syntax-final/`. Compare matched source paths after reviewing the source migration. Peddle counter comparisons cover executed CPU cycles, instructions, and intercepted-call counts. VICE checks the C64 environment and ROM banking.

The final compiler passed 1,012 unit tests and 200 positive, 566 compile-fail, 9 runtime-fail, and 109 smoke cases under Peddle. Twenty compile-fail cases exercise the new spellings and validation paths. The assembler verified 96 demos and the section-marker gate verified 74 fixtures. VICE passed all 97 plans. Final PRGs and disk inputs match the full VICE run byte for byte, and the ROM placement and REU DLL plans were rerun using the final compiler.

The 308 matched host executions produced the same 320,848 PRG bytes and 7,097,458 executed 6510 cycles. Every matched PRG and every available ABI stack measurement matched individually. All 211 demo and dependency PRGs and all three sample application PRGs also matched. The standalone ReadyOS sample was assembled and compared. The new imported-callconv fixture is measured separately from the regression baseline.

The isolated size report compared 799 matching artifacts and reported zero byte delta on each. The host debug compiler grew from 10,007,032 to 10,220,424 bytes with the new parser. A ten-batch alternating smoke measurement for four host CLI invocations returned median times of 5,090.1 ms before and 5,108.6 ms after. This small sample measures wall-clock compile time and is separate from the exact target-cycle comparison.
