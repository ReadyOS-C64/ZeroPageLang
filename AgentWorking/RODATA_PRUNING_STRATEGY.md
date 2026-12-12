# Source constant storage pruning: R25 census and design boundary

2026-11-10. Read-only investigation. No production source, compiler installation,
shared emulator output or pure optimizer module changed. The present corpus does
not show a large immediate win: **six data objects / 35 bytes in four PRGs**.
This remains useful library dead-data infrastructure, but should not displace a
measured loop/addressing optimization on performance grounds.

## Existing architecture and public interfaces

`storage.emitRoDataConstants` emits every unplaced source string and array
constant, grouped by `module_owner`. Arrays are validated during that emission.
`emitNamedRoDataConstant` emits explicitly placed constants separately. Source
function pruning already retains exported functions, module exports, configured
ABI functions and fixed function placements, then follows known calls. It does
not select the source constant lists.

The actual current schema distinguishes source declarations from binary exports:

- `StringConstant` has name/owner/bytes; `ArrayConstant` has name/owner/type/values.
  Neither has a public/exported bit. `Program` retains both lists for semantic
  lookup. In `parser.parseProgram`, `pub` is consumed before a top-level const
  and is not stored in either constant object.
- `Function.exported` and `ZeroPageModule.exports` do express runtime roots.
  `ModuleExport` contains an export name and **function_name**, not a data symbol.
  The supported module ABI documents function exports; no binary data-export
  schema was found in the current AST or ABI docs.
- `cli.loadProgram` parses and merges imported declarations with prefixed names
  and module owners. The unused imported titles found below are ordinary
  `const`, not `pub const`. Current imported constant lookup does not provide a
  separate retained visibility field that a data-export root pass could consult.

Consequently `pub const` is not an existing promise to emit a named binary data
export. Its source declaration must remain available to compile imports and
compile-time uses. Do not turn that observation into a new language visibility
rule: the current parser loses that distinction, and language docs do not define
an independent binary data-export contract for it. A future object/library ABI
that supports exported data needs explicit typed data-export metadata and roots.
Reachable runtime code in every exported function must already root its actual
data references. Explicit constant placements are also roots even without users.

For a first implementation, skip DLL/module/loader programs, all programs with
any placement, and retained opaque ASM. That preserves those interfaces without
guessing which published addresses an external consumer may observe.

## Frozen corpus evidence

The census checked all **288 frozen R25 source/artifact pairs**, verifying source
and PRG hashes against `round25-after.jsonl`. It loaded actual local imports
through the compiler's CLI loader in a private source copy and used the real
retained-function graph. It inspected typed constant declarations, retained
bodies, `.len`/range metadata, address/index observers, actual source rodata
sections, assembled labels and case-folded symbol uses. It independently counted
each object's `.byte`/`.word` payload and checked the assembled span. This is not
a string grep proposed as an ownership proof.

| Observation | Objects | Bytes | Programs |
| --- | ---: | ---: | ---: |
| All named source string/array data | 127 | 1,325 | 48 |
| No conservative retained-AST mention | 8 | 62 | 6 |
| No noncomment symbolic use in emitted assembly | 6 | 35 | 4 |
| Both checks plus conservative safety barriers | 6 | 35 | 4 |

The eight AST-unmentioned objects are not all dead: two strings are actually
addressed by source ASM. Their 27 bytes remain protected. Compiler-created lookup
tables and inline literal/runtime data are outside this source-constant census.

The six candidates are:

| Frozen source | Constant data | Bytes | Why storage is unnecessary |
| --- | --- | ---: | --- |
| `examples/small/29_module_rodata_assets.zp64` | `assets_title` | 12 | Imported title has no retained runtime user; literal array reads remain |
| `tests/fixtures/emu/lang/pass/parity/modules/rodata_imports.zp64` | `assets_title` | 8 | Imported title is unused; numbers/points remain |
| `tests/fixtures/emu/lang/pass/parity/calls/broad_language_parity_extra.zp64` | `prefix`, `suffix` | 3 + 2 | Parser has flattened their bytes into `joined` |
| `tests/fixtures/emu/smoke/strings_concat.zp64` | `hello`, `world` | 5 + 5 | Parser has flattened their bytes into `joined` |

The named `expectString` assertions in the parity fixture use resolved string
sources and lengths (`test6502_emit.emitCall`); they are not arbitrary address
reads. The joined object remains rooted. Raw absolute memory assertion hooks
remain a conservative barrier in the analysis, along with pointer/address
observation and unchecked dynamic indexes. None of these barriers applies to
the six candidates. The two imported array users have literal, validated in-range
indexes. No core or Oscar64-inspired reference workload has an unused constant
candidate in this frozen corpus, and no unused array candidate was found.

The 35 bytes are existing payload opportunities, not measured new PRG savings.
No optimized PRG was produced. Removing only data intrinsically saves no CPU
instructions; moving retained indexed/string data can change page-cross timing.
The data currently follows function/runtime code and static storage, before
compiler lookup data, so layout and observer checks still matter.

Evidence is private under `build/call-argument-agent/rodata-strategy/`:
`census.log` contains the actual loader/AST facts; `opportunities.json` records all
288 rows, import/source/artifact hashes, barriers and canonical data sizes;
`analyze.py`/`shapes.log` contain the frozen machine check. The source corpus and
compiler pin remain unchanged.

## Prefer emission selection, retaining semantic declarations

Add an internal retained-data selection to the emitter rather than deleting
constant declarations from `Program`. `findString`/`findArray` must still work
for `.len`, compile-time concatenation, array typing, bounds checks and normal
diagnostics, even when the constant needs no emitted storage.

The existing pipeline already performs complete dry emission before function
pruning to preserve invalid-but-unused diagnostics. Preserve and extend that
boundary: validate **all** declarations and array literals, including an unused
array's enum/custom values, before suppressing any data. Skipping
`emitRoDataConstants` without a replacement validation path would otherwise hide
the checks currently performed there. Keep the parser as syntax front door.

After full validation and function reachability:

1. Build canonical identities for source constants, source runtime uses and
   compile-time-only uses. Seed from every retained/exported function body and
   any actual code/data address reference. Root explicit constant placements;
   initially exclude all placement/module/ASM programs as above.
2. Walk every supported expression, statement and builtin, including for sources,
   array/field indexes, string append/format sources, test string sources and
   all address constructors. Resolve local shadowing and imported prefixes with
   ordinary semantic binding rules. Treat unknown effects as a keep/barrier,
   rather than silently dropping a new AST variant.
3. Keep metadata-only constants in the AST but omit their runtime data when no
   runtime use remains. A `.len` query or `for (0..array.len)` does not itself
   read the array. Current top-level string concatenation is eagerly flattened;
   its original operands need no stored bytes when otherwise unused.
4. Follow initializer dependencies for any future address-containing constant
   form. Current supported array scalar/enum values are literal data; struct
   arrays recursively emit validated literal fields. Current string bytes are
   already self-contained. Do not assume those restrictions will remain forever.
5. Emit selected objects in their original order and owner sections. Preserve
   section balance and every retained source/helper label. Compiler lookup data
   and unrelated runtime strings require their own identities and proof.

An optional late machine check can confirm that omitted storage has no symbolic
references after ordinary lowering. It is a backstop, not a replacement for the
semantic selection and memory-observation proof. The census's generic name walk
is deliberately conservative and can overkeep shadowed/same-spelled names; it is
analysis support, not a production binding resolver.

## Cross-object access is the central safety issue

The R26 `arg0+2` alias lesson applies directly. An object with zero occurrences
of its own label can still be read through another object's base plus an offset,
an indexed operand, an alias/address expression, or a pointer whose address
escaped earlier. Removing a middle object can also change bytes observed after
it through such a window. Assembly tokens are case-insensitive under the pinned
64tass invocation; references, definitions and alias collisions must be matched
with case folding. Quoted/unknown symbolic uses should conservatively pin.

Language docs explicitly say runtime array indexes are **unchecked**. That is
not permission to assume an unproved index stays within the declared object or
to invent an undefined-behavior rule. A direct byte/word array access can inspect
adjacent storage through its effective index window; record-stride/pointer paths
need their complete address-width model. A used base can protect another
otherwise unmentioned object's bytes. An escaped address can make the reachable
window much wider. Source structs/arrays and compiler-generated string or lookup
loops require their actual access bounds, not a shared-prefix heuristic.

The first safe step can reject any retained unchecked dynamic-index or address/
pointer observation when selecting dead data. The census also rejects raw memory
observer hooks and ASM. Later range analysis may prove a bounded `for`/while
access stays within its object and admit more cases. Alternatively protect the
complete canonical address interval reachable from every live base, including
offsets/aliases and the bytes that would slide into it after deletion. An AST
emission pass still changes layout, so choosing the AST layer does not by itself
solve this problem.

## Validation and priority

Before landing, add positive cases for unused private/imported constants,
compile-time concatenation and `.len`-only use, plus a retained exported function
that is the only runtime reader. Add negatives for full public/module/placement
roots, ASM with upper/mixed-case symbol spellings, `base+offset` into the next
object, unchecked byte/word/record indexes, escaped constant addresses, aliases,
and different owners sharing a physical address. Verify invalid unused constants
still diagnose. Preserve canonical pointer identity in differential tests; do not
claim arbitrary pointer address bytes stay equal across relinking.

Compare saved same-source PRGs and Peddle behavior before claiming a size gain;
keep any page-layout timing regressions. This corpus supports at most a 35-byte
initial payload opportunity, smaller than broad call-storage or loop work.
Implement it when building durable module/library tree shaking, with explicit
binary interface roots, rather than presenting it as the next large performance
improvement. No compiler flag or new source syntax is needed for the internal
selection mechanism.
