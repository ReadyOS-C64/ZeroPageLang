# Private leaf parameter coalescing

R63 redirects a private leaf's read-only word parameter to its caller's
resident word. The retained source graph must identify one direct typed call
with a plain identifier argument. The assembled input must have one matching
JSR, uniquely owned and disjoint caller/formal cells, a straight-line leaf
starting with the original high and low reloads, and a balanced stack through
its terminal RTS. Whole-image memory proof excludes raw or indirect accesses
that could observe the removed formal or instruction layout.

The pass removes the caller's capture and the callee's two-byte formal.
The callee still starts with LDX and LDA, which restore the same A, X and N/Z
before their first use. The call, return, arithmetic, and other live state
are preserved. Where an earlier pass forwarded a reload, the immediately
preceding caller publication must supply both exact byte values. Managed
scratch operands must be backed by a physical claim. Scalar allocation,
opaque assembly, exported helpers, configured ABIs, placements and loaders
retain their existing lowering.

| Same-source workload | PRG bytes R62 → R63 | Peddle cycles R62 → R63 |
| --- | ---: | ---: |
| Literal pointer I/O | 260 → 248 | 317 → 303 |
| Repeated private leaves | 328 → 298 | 5,785 → 5,191 |
| Matched odd constant multiplication | 669 → 579 | 294,226 → 265,930 |

Odd multiplication removes six private words and 78 instruction bytes.
Across all 262 inputs its timed cycles fall 9.6%, with two zero-page bytes
touched and seven added hardware-stack bytes at peak in both builds.
The matched bounded reduction and page-crossing copy produce identical PRGs.
The 297-program corpus has 295 byte-identical builds. All 297 zero-page
records and physical aliases match, as do 103 saved module and placement
controls. The 239 original programs retain their cumulative 10.2% size gain.

The 888 unit tests, full Peddle suite, 74 section fixtures, 96 small demos
and two sample apps passed. The managed VICE probe shrinks from 462 to 432
bytes with the same ten zero-page claims and passes all eight steps. The
changed literal-pointer probe also passed its eight original steps on a fresh
run. The 97 standard and 11 other focused runs bind to exact input identities.
Independent native verification covers 1,339 normal execution pairs, 3,424
dynamic coalesced call pairs and 700,800 direct leaf stress pairs. The
isolated assembly guards exercise optional TXA and reject alternate entry,
out-of-slot references and writes to the caller word.

Evidence is in [the corpus comparison](optimization/round63-comparison.md),
[memory measurements](optimization/overall-memory-through-round63.md),
and [VICE verification](optimization/round63-vice-verification.json).
