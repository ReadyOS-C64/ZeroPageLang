# R41: preserve pending words and pointer bases during indexing

Accepted compiler: `a04be736eacb0a8e3b3834455d45e66e4f27501b339cd66396befaac2405b95c`.

Four admitted numeric word-store paths held the RHS in shared arithmetic
scratch while evaluating the index: ordinary arrays, record fields, pointer
struct arrays, and many-item pointers. A real word comparison in an index
callee overwrote that scratch. Each old program stored and returned `$0002`
instead of its unchanged RHS `$c1f0`.

Complex indexes now hold the two RHS bytes on the hardware stack. After address
evaluation, restore A/X and write low then high. Existing Value lowering has no
arithmetic-scratch writes; its fast path remains. The actual multiply/address
helpers use separate scratch. Do not widen that exception by source type alone.

Many-item pointer lowering also previously saved its base in `ptr_tmp` before
evaluating the index. Index calls and indirect field loads can overwrite that
base. Hold it on the hardware stack when required, save the computed offset,
and restore the base before adding the offset. The original base-before-index
order is preserved. The pointer-struct array path retains its separate existing
index-before-base order. This also fixes affected byte stores and byte/word reads.

These holds use two to four temporary hardware-stack bytes per active operation,
with no additional resident word or ZP claim. Nested calls add their ordinary
stack use. Hardware stack balance and live caller bytes are tested; unused stack
bytes are not compared as stable source storage. No whole-program peak stack
saving or new recursive array-store language support is claimed. The admitted
recursive software-stack index helper passes; an all-stack array store still
rejects. R39 pointer-field resident words remain separate. Compound indexed
assignment still evaluates its index twice in existing lowering; the repair
preserves that existing path and does not establish correct single evaluation.

## Verification and measured impact

760 units (746 compiler + 14 runner), full host 175 language / 546 compile-fail /
7 runtime-fail / 109 smoke, 74 section fixtures, 96 demos and eight report tests
pass. The new composed fixture fails on R40 and passes on R41: 2,120 PRG bytes,
5,475 stepped cycles, 1,693 instructions and 12 hooks. It has no valid old timing.

96 actual main CLI triples bind the private word-store matrix: three word types,
four paths, eight index forms, 69,888 scoped calls under 32 nondecimal statuses.
Four of those images separately run every 65,536 RHS value at initial P `$20`
(262,144 calls). Source values, object bytes, formals, canaries, AX, SP and live
caller stack are independent oracles. 33 simple/literal/field controls have
complete prior output identity. No whole-RAM or incidental CPU equivalence to
wrong output, arbitrary native alias domain, or source decimal promise is claimed.

15 additional exact main CLI triples bind independent QA: 184 candidate runs
(180 direct, four whole entries), six saved extra R40 read/byte failures, declared
formal aliases, volatile order, nested stores, recursive index helper and explicit
transient SP observation. Allocation-failure groups pass. A scalar-stack module
export reaching the array helper remains rejected by both compilers; this is
not a new module execution claim. All 103 saved module/placement PRGs are exact.

Of the 289 prior artifacts, 287 are byte-identical. All prior label sequences,
input hashes and ZP policy records are preserved. Three core policies are exact
to R40. The conservative base hold treats transparent cast indexes as complex:
`23_as_casts` grows 1,141→1,201 bytes and 10,571→10,703 cycles; the parity casts
fixture grows 637→657 bytes and 683→727 cycles. Independent direct-field control
grows 62→72 bytes / 57→79 cycles, including lost pointer-add forwarding. All
three costs remain visible. The next optimization follows this evidence: prove
actual direct field access and transparent numeric casts need no extra hold.

Original 239 artifacts now total 296,968→268,680 bytes (28,288 fewer / 9.5%).
122 smaller, 110 unchanged, seven larger; original timed 124 faster, 109
unchanged, none slower. Core remains 4,157 bytes / 537,218 cycles.

Evidence: `optimization/round41-{source-freeze,build-verification,
corpus-invariants,native-provenance,cumulative-summary}.json`, before/after and
comparison reports, `build/word-field-pending-repair`, and
`build/word-pending-qa-agent/provenance.json`. Latest real VICE/ROM remains R30.
