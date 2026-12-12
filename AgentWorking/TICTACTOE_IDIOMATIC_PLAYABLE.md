# Tic Tac Toe Idiomatic Playable Sample

Added `sampleapps/tictactoe/tictactoe_idiomatic.zp64` as the tracked playable variant of the previous side-by-side idiomatic experiment.

The variant keeps the full C64 app surface: `c64` import, screen rendering, color RAM drawing, keyboard handling, inline asm border/badge writes, and the infinite play loop. It follows the newer ZeroPage source shape from the comparison build:

- `render` and `drawBoard` pass `*Board` instead of copying `Board` by value.
- Typed enum contexts use short enum literals where supported, such as `won == .x`.
- Cursor movement uses scalar `if` expressions.
- `renderOutcome` intentionally remains an `else if` chain because the attempted switch form previously lowered but produced branch-distance pressure in the large UI dispatch.

Verification on 2026-06-14:

```text
scripts/verify_sampleapps.sh --vice
```

Result:

- `sampleapps/tictactoe/tictactoe.zp64` compiled and passed VICE automation.
- `sampleapps/tictactoe/tictactoe_idiomatic.zp64` compiled to 9,890 bytes and passed VICE automation.
- The script reported `verified 2 sample app(s)`.

Follow-up verification on 2026-06-14 expanded the shared Tic Tac Toe VICE plan to keep full player-scenario assertions while capturing representative milestone screenshots:

- invalid move;
- two-player X win;
- two-player draw;
- AI O win;
- AI dead draw.

The rerun passed for both the original and idiomatic sample apps. The idiomatic run wrote screenshots under `logs/vice_auto_20260614_201520/screens/`.
