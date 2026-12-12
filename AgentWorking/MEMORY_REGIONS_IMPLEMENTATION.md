# Configurable Images and Named Memory Regions

## Landed scope

The three small stages are implemented without an environment-specific runtime profile:

1. `zeropage_options.image` configures PRG load address, executable entry, BASIC stub, and exclusive resident ceiling while preserving the legacy defaults.
2. `zeropage_options.memory.regions` provides one named C64/REU reservation table used by placements, stack, near/far arenas, module windows/staging, and module REU cache.
3. `.memory.placements` supports direct LMA=VMA placement and compact `.startup_copy` LMA/VMA placement, including BASIC/KERNAL-hidden RAM and resident call gateways.

The `.zpmap.json` handoff records image configuration, all regions, and placement LMA/VMA ranges. An embedding OS can therefore validate or package a program without compiler-side OS knowledge.

## Safety and intentionally small limits

- Regions are non-empty, in-range, non-overlapping partitions within their address space.
- Named consumers are checked for the correct C64 or REU space and for final PRG conflicts.
- BASIC stubs currently require a PRG load address of `$0801`.
- Placed functions currently use static frames. `main` and module exports cannot be placed.
- Banked calls use resident gateways and scalar/pointer/enum boundaries.
- Resident references to constants hidden under ROM are rejected unless the referring function shares that placement.
- KERNAL-hidden placements reject known KERNAL, keyboard, and disk dependencies.
- Direct placement is intentionally sparse in a contiguous PRG; use startup copy for a compact fixed-address resident segment.

## Arena and DLL relationship

Named regions are the common allocator vocabulary, not a replacement for Memory Arena or module lifecycle. Arenas consume C64/REU region names. DLL load windows, staging buffers, and REU caches consume the same names. Module residency, relocation, activation, caching, eviction, and ownership remain module-runtime responsibilities.

Fixed resident placements and DLL payloads remain distinct ownership models. A sparse direct placement can expand a contiguous PRG through its gap and is not packaged into a relocatable DLL row. This is deliberate: startup-copy placement covers compact fixed-run-address code, while the module/REU path covers independently loadable and evictable code.

## Verification

- `zig build test` covers parser, validation, codegen, map, and VICE plan generation.
- `zig build emu-test` passes with 123 language-pass, 526 compile-fail, 7 runtime-fail, and 109 smoke cases.
- Peddle fixtures prove raw custom images, direct placement, KERNAL-hidden startup copy, named arenas, named DLL windows, and named REU cache.
- Focused VICE plans for examples 95 and 96 pass, proving screen-visible execution, direct and arena bytes, `$0001` restoration, DLL activation, and REU-backed caching.

## Follow-up candidates

- Allow reusable region-set imports or package-provided region contracts once ownership precedence is specified.
- Add optional linker packing of multiple startup-copy placements by hot/cold group.
- Consider placement-compatible module payload selection only after fixed resident ownership and relocatable row ownership have an explicit shared packaging contract.
