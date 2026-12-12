# Repository reconciliation, December 11, 2026

The active development checkout is `/Users/karlprosserpp/dev/c64projects/ZeroPageLang`, branch `main`, with origin https://github.com/ReadyOS-C64/ZeroPageLang.git. The original `zig64` folder was a separate Git repository without a remote. Its compiler optimization work had not reached the public repository. Do all subsequent development in `ZeroPageLang`. The obsolete checkout has been removed after all canonical checks passed and checkpoint `c29cd16` was pushed. Its ignored build/evidence artifacts are preserved in the canonical checkout.

## Preserved checkpoints

- Published state: `38ff1c9`, backed up as `codex/reconcile-github-before-20261211` on origin.
- Local optimization checkpoint: `bf771cb79a97b0fb2cd805018f2f1bd21b11c876`; subsequent retrospective report checkpoint `cf2763b` on `codex/reconcile-local-optimization-20261211` on origin.
- The repositories have unrelated Git roots. The merge records both histories, using the initial public snapshot `61664f4` as the file-content comparison baseline. No forced push, source deletion, or worktree replacement is involved.

## Integration decisions

Keep the published tutorial/site, downloadable sample disks, source-preview/repository instructions, package paths, typed current-module payload scan fix, typed DLL examples and spreadsheet fixtures. Integrate the later optimizer modules, static/stack examples, regression fixtures, scripts and detailed optimization history. The emitter and build-step changes merge cleanly; documentation conflicts retain both sets of useful additions. Preserve publication metadata where the local copy would regress it.

Ignored binaries, native proof tools and logs were moved into the canonical checkout. Optimization baselines/rounds are at `build/opt-after/`; old build artifacts whose names conflicted are at `build/reconciliation/legacy-build/`. Historical logs retain their paths under `logs/`, with an archived old latest pointer under `logs/legacy-pre-reconciliation/`. The complete original Git metadata and a verified portable bundle are under `build/reconciliation/`. Generated Zig/Python caches and duplicate tracked source were removed. The old `zig64` path is now a compatibility symlink to `ZeroPageLang` because the desktop chat still names that historical path: there is one real checkout. Empty `a.out` and Python bytecode caches are excluded from Git checkpoints. Git checkpoints preserve the source and durable results; they do not claim to archive ignored build outputs.

## Optimization status

R273 is the last accepted round. R274 scratch-allocation work is preserved as development work: its root and host tests previously passed, but native correspondence/adverse checks and settled VICE validation remain incomplete. Do not claim its predicted allocation savings as accepted results. Repository reconciliation itself introduces no new optimization claim.

## Verification

Fresh checks from the canonical checkout:

- ReleaseSafe `zig build test`: 1,719 root and 15 runner tests pass.
- `zig build emu-test`: 246 language passes, 571 expected compile failures, 9 expected runtime failures, and 109 smoke cases pass.
- Small-demo builds: 96 pass; section marker verification: 74 pass with byte-identical output after stripping comments.
- Python 3.14: 25 script tests and 16 app/build-tool tests pass.
- Standalone and ReadyOS spreadsheet images build.
- Standard VICE suite: 95 small-demo plans and 2 game plans pass; 512 successful recorded steps, no degraded steps. The build list includes demo 01, which the standard VICE loop omits; a supplemental border plan will cover it.
- Spreadsheet VICE: 376 standalone and 469 ReadyOS steps pass, including both saved-workbook checks.
- Supplemental border VICE plan passes with observed VIC register `$f6` (color 6). The initial probe was corrected for autostart timing and full hardware register representation; compiler/source unchanged.
- Total: 100 successful final VICE plans, 1,360 recorded steps; all 96 small demos have VICE coverage.

The independently audited import retains all published paths and 9,035 exact local copies. Production source differs from the preserved local checkpoint only by GitHub's typed-DLL payload scan fix. Publication-only improvements in package paths, release/readme instructions, tutorials, examples and assets remain. Historical patch files and generated ASM snapshots retain their original bytes, including inherited whitespace.

See `reconciliation/2026-12-11-preservation.json` and ignored `build/reconciliation/` for source/image fingerprints and detailed test provenance.


## Follow-on work

Continue only in the canonical checkout. Research the full pinned Oscar64 codebase (`c7b83577c5e7c5e61208d18dd38d89d27886e46c`), then Prog8 and LLVM-MOS, before choosing a larger reusable optimizer refactor. Keep accepted R273 measurements separate from provisional R274 allocation work. Use fast Peddle/unit measurements across both calling conventions and complete applications; reserve VICE for settled batches.
