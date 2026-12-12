# ReadyOS Tic-Tac-Toe integration notes

## Delivered proof

- The application is a raw ZeroPage PRG at `$1000`, with an exclusive resident limit of `$c600`.
- The ReadyOS shim remains resident at `$c600-$c9ff`; no shim bytes are linked into the application.
- Focused TUI and input behavior was reimplemented from the ReadyOS C modules in local `.zp64` imports.
- F2 (`$89`) chooses the next loaded token, F4 (`$8a`) chooses the previous loaded token, and Ctrl-B (`$02`) returns to the launcher.
- Terminal transfers use standalone absolute inline-assembly jumps so no ZeroPage return address is inherited by the next application.
- Packaging derives a normal release D81, replaces its focused app catalog, inserts `tictactoe`, preserves ReadyOS directory grouping, and emits a repeatable VICE task plan.
- Focused VICE plans boot through ReadyOS, exercise the complete visual/gameplay flow, switch F2 to Editor and F4 back, and return to the launcher with Ctrl-B.

## ReadyOS UI revision

The initial proof screen used several disconnected frame fragments and an outer border that did not match normal ReadyOS applications. A subsequent multi-screenshot audit also found that its two-row title frame left mode/player/turn data outside the box, and that the help vertical-line loop could wrap its 8-bit screen offset. The final layout follows the common TUI hierarchy instead:

- a connected 40-column, three-row title window with a yellow centered title;
- a status row inside that header containing mode, player roles, and turn, with cyan values;
- a centered, connected tic-tac-toe grid with the original red X, cyan O, and yellow selection glyphs;
- one centered status sentence below the board;
- two gray command rows plus the ReadyOS navigation row at the bottom, with no side or bottom application border;
- an F8 help overlay matching the canonical {1, 4, 38, 16} Editor/Simple Files popup rectangle, with four exact corners, continuous edges, and an explicitly cleared interior.

VICE assertions cover F8 open/close, help navigation text, one-player and two-player header status, a fully completed AI-mode frame, absence of dead-draw text during normal play, midgame turn text, separate win/restart and invalid states, and ReadyOS navigation. Final review uses six application screenshots: initial, AI, help, midgame, win, and invalid.

## Incremental 1 MHz rendering

The gameplay loop no longer calls the full-screen renderer after every key. It snapshots only the nine board bytes plus the prior cursor, turn, outcome, and message, then applies a bounded damage update:

- cursor movement repaints the old and new 3x3 glyph cells only;
- a human/AI move repaints only cells whose board value changed, plus the selected cell;
- a two-player turn change replaces only the single value character inside the header;
- invalid/cleared feedback repaints only row 20;
- mode changes and returning from an overlay are the intentional full-redraw boundaries.

The highlighted cell is white, X is yellow when unselected, and O remains cyan. Normal gameplay uses rows 20, 22, and 24 for context and controls; the redundant F2/F4/Ctrl-B line is absent because those global bindings remain documented in F8 help.

Game completion paints one persistent ReadyOS-style result window over the complete board. It contains the result and F1/F3 restart choices, clears the bottom gameplay help once, and ignores ordinary gameplay keys until a mode key starts another game. Delta rendering is gated on the previous state being playing, so queued keys cannot repaint a selected board cell through the modal.

The header's left edge is not offset: its top-left, interior-left, and bottom-left glyphs are written to $0400, $0428, and $0450, respectively. The visible margin in screenshots is the VIC-II border outside the 40-column screen.

## Observed lifecycle

ReadyOS correctly caches and restores the application snapshot. The current application then re-enters `main` at `$1000` and initializes a new game, so F4 proves cache/switch compatibility but not a stateful game resume. Stateful resume needs the lifecycle trampoline and hosted state design in `docs/readyos-precog.md`.

The VICE monitor can stall after its initial launch capture or where a ReadyOS switch meets a large REU DMA. The proven harness nudge is `warp on`; binary register reads and the text monitor's `x` command did not release the boundary. Long visual sessions can exhaust the monitor connection before later REU transitions, so packaging emits three focused fresh-emulator plans: UI/gameplay, F2/F4 cache switching, and Ctrl-B launcher return. These are automation transport details, not application or shim workarounds.

## Design boundary

ZeroPage named C64/REU regions, Memory Arenas, resident placements, and DLL windows already share one validated reservation table. Under ReadyOS, the region resolver must use ReadyOS resource allocation for REU-backed consumers. Fixed physical `.reu_cache` ownership is appropriate only for standalone mode.
