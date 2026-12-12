# Tic Tac Toe Memory And ABI Comparison

This note records the side-by-side Tic Tac Toe size checks from the current ZeroPage workspace. The app source under `sampleapps/tictactoe/tictactoe.zp64` was left unchanged; experimental variants and binaries were written under `build/tictactoe-size-compare/20260528_211351/`.

## Current App

The current Tic Tac Toe app builds as a static-frame program. It has no `zeropage_options` block, so the compiler uses the default `.static` ABI. The generated map confirms `static_frame` sections and no `zeropage_stack*`, `zeropage_module*`, REU cache, module registry, load-window, or `.zpmod` sidecar output.

Current rebuild:

| Variant | PRG bytes | Payload bytes | Load range |
| --- | ---: | ---: | --- |
| Current static app | 9,866 | 9,864 | `$0801-$2e88` |

Map split:

| Bucket | Bytes |
| --- | ---: |
| Function code | 9,516 |
| Static frames | 243 |
| Compiler scratch | 18 |
| Runtime data | 1 |
| Constant rodata | 33 |

The only runtime-style code pulled in is from helpers actually used by the app: screen clear, blocking PETSCII keyboard wait, and one keyboard byte. The dynamic module / DLL-style loader work remains demand-driven and does not add standing bytes to this app.

## Historical Baselines

| Build point | PRG bytes | Payload bytes | Delta vs current |
| --- | ---: | ---: | ---: |
| Pre-optimization baseline | 20,205 | 20,203 | -10,339 bytes |
| First optimized round | 9,903 | 9,901 | -37 bytes |
| Later pointer/struct regression | 10,984 | 10,982 | -1,118 bytes |
| Current static app | 9,866 | 9,864 | baseline |

The current app is slightly smaller than the first optimized 9.9 KB build, and about 10% smaller than the later 10.98 KB regression.

## Stack Helper Experiment

The full app cannot be switched to `.stack` today. A full `.abi.default_frame = .stack` variant fails with:

```text
unsupported stack frame aggregate; stack frames currently support scalar values and near pointers only
```

That is expected: Tic Tac Toe owns `Game` / `Board` aggregates, arrays, C64-facing helpers, and rendering code that are outside the current executable stack subset.

A valid side-by-side variant moved only `pixelOffset(base: u16, pixel: u8) u16` to `.stack`, with an explicit local type required by the stack subset:

```zig
pub const zeropage_options = .{
    .stack = .{ .base = 0xc800, .size = 0x0400 },
    .abi = .{ .functions = .{ .pixelOffset = .{ .frame = .stack } } },
};
```

| Variant | PRG bytes | Payload bytes | Delta |
| --- | ---: | ---: | ---: |
| Current static app | 9,866 | 9,864 | baseline |
| `pixelOffset` stack helper | 9,952 | 9,950 | +86 bytes |

Map split:

| Bucket | Static app | Stack helper | Delta |
| --- | ---: | ---: | ---: |
| Function code | 9,516 | 9,605 | +89 |
| Static frames | 243 | 238 | -5 |
| Compiler scratch | 18 | 20 | +2 |
| Runtime data | 1 | 1 | 0 |
| Constant rodata | 33 | 33 | 0 |

This is a reasonable tradeoff for call-lifetime storage or recursion, but not a size win for a tiny helper. The stack bridge, guard, return scratch, and software-stack initialization cost more than the saved static frame bytes.

## Guidance

Keep ordinary C64 apps on the default static ABI unless a helper specifically needs reentrant call-lifetime storage, recursion, or stack semantics. Use `.stack` selectively for scalar helpers, and expect small helpers to grow until the stack bridge and label/branch lowering are optimized further.

Keep module loader and REU/DLL-style features explicit. The current evidence shows they do not add bytes to apps that do not declare module metadata or call module/REU APIs.

## Idiomatic ZeroPage Variant

A second side-by-side source variant was created at `build/tictactoe-size-compare/20260528_211351/tictactoe-idiomatic.zp64`. This variant keeps the app behavior and static ABI, but uses newer supported ZeroPage source style where it improves the shape:

- Pass `*Board` through `render` / `drawBoard` instead of copying `Board` by value for rendering.
- Use context enum literals in already typed enum comparisons, such as `won == .x`.
- Use scalar `if` expressions for compact cursor movement returns.
- Keep the large `renderOutcome` UI dispatch as an `else if` chain. A switch statement variant lowered but produced 6502 branch-too-far assembly, so the current switch lowering is not yet the best tool for large UI output blocks.

The idiomatic variant compiled successfully:

| Variant | PRG bytes | Payload bytes | Delta vs current |
| --- | ---: | ---: | ---: |
| Current static app | 9,866 | 9,864 | baseline |
| `pixelOffset` stack helper | 9,952 | 9,950 | +86 |
| Idiomatic pointer/render variant | 9,890 | 9,888 | +24 |

Map split:

| Bucket | Current static | Stack helper | Idiomatic variant |
| --- | ---: | ---: | ---: |
| Function code | 9,516 | 9,605 | 9,552 |
| Static frames | 243 | 238 | 231 |
| Compiler scratch | 18 | 20 | 18 |
| Runtime data | 1 | 1 | 1 |
| Constant rodata | 33 | 33 | 33 |

The pointer/render variant reduces static frame bytes by 12, mostly by avoiding by-value board storage in render paths, but code grows by 36 bytes. The net cost is 24 bytes. That is a reasonable source-quality tradeoff: it better expresses ownership and avoids aggregate copying in the source model, even though current codegen still pays a small pointer-materialization cost.

This variant also emits no `zeropage_stack*`, `zeropage_module*`, `zeropage_reu*`, or `zeropage_heap*` symbols. Like the current app, it does not pull in the module loader or heap/REU runtime.
