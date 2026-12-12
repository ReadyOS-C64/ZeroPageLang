# R23 boolean materializer retest fold

Implemented only `src/codegen/tass64/boolean_materialization.zig`. Pipeline and
emitter integration are owned by main. The pure API borrows assembly and returns
`Result { assembly: []u8, stats: Stats }`; the caller frees the owned assembly.
Stats expose `folds`, `bne_folds`, `beq_folds` and `bytes_saved`. With no accepted
pattern the output is an exact owned copy. A second run is idempotent.

## Admitted shape

The pass matches nine consecutive significant lines, ignoring but preserving
blank lines/comments:

```asm
    lda #0
    jmp done
true_label:
    lda #1
done:
    cmp #0
    bne next_label       ; alternatively BEQ
    jmp other_label
next_label:
```

There may be an arbitrary producer and optional false label before this shape.
The pass never changes that producer, its reads/effects, or evaluation order.
Exact decimal `#0`/`#1`, known mnemonics and simple symbolic branch targets are
required. Additional real instructions, labels, directives, alternate values,
address modes or a value-only materializer fall back intact.

All original labels retain their names and order. `done` must have exactly one
definition and exactly one noncomment symbolic reference: its original JMP.
Any other branch, address immediate, assembler expression, alias, data word or
unknown symbolic use rejects the pattern. `true_label` and `next_label` must
also have unique definitions. Additional entries to those labels remain safe:
the true entry executes LDA #1 before SEC, and the next entry is unchanged.
Token matching avoids confusing `done_extra` with `done`; quoted symbolic
occurrences may conservatively pin the pattern. Any retained inline-assembly
marker disables this whole pass. Main additionally gates module images and all
placements initially: comments carrying relocation metadata must not be left
attached to a different instruction/target without a separate relocation proof.

## Rewrite and physical flags

For BNE, the false path becomes `LDA #0; SEC; JMP other_label`; the true path is
`LDA #1; done: SEC`, falling directly into `next_label`. This removes five
instruction bytes. The nominal path savings are five false / three true cycles,
with any removed taken-branch page-cross cycle additional.

For BEQ, the false path becomes `LDA #0; SEC; JMP next_label`; the true path is
`LDA #1; done: SEC; JMP other_label`. This removes two instruction bytes. Nominal
path savings are three false / two true cycles, again excluding any removed
taken-branch page-cross penalty.

At the original next/other endpoint, A is still exactly 0 or 1 and NZ describes
that value. CMP #0 sets C for both those values; SEC explicitly preserves that
otherwise easily lost effect. CMP and SEC do not modify V/I/D. X/Y, all memory,
SP and hardware-stack behavior are unchanged. Decimal mode does not alter CMP
or SEC. No PHP/PLP, stack normalization, argument substitution or new memory read
is introduced. This is a local endpoint argument; actual CPU execution proof is
owned by the independent native QA worker and is not claimed by these units.

## Verification

Seven substantive standalone Zig tests cover exact AND/OR outputs, both fixed
value paths and destinations, retained producer/labels/comments, whitespace,
idempotence, external join/address/data/alias uses, duplicate labels, global ASM,
malformed/value-only patterns and every allocation failure. The allocating
writer represents backing allocator failure as WriteFailed, normalized to
OutOfMemory only in the allocation-failure test adapter. Tests use the testing
allocator and private cache directories; no leaks were reported.

```sh
../zeropage-tooling/bin/zig test src/codegen/tass64/boolean_materialization.zig \
  --cache-dir build/zero-page-agent/boolean-cache \
  --global-cache-dir build/zero-page-agent/global-cache
```

Log: `build/zero-page-agent/boolean-unit.log`. Required independent native proof
compares AXYP/SP, source objects/RAM and ordered reads across both paths, nested
effects and ambient decimal/flag cases, before any size/performance claim.
Main will run the accepted old optimizer first, this fold next, then source-owned
ZP allocation. It must use a pinned same-source pre-fold compiler and preserve
all negative/no-match binaries and semantic-map checks.
