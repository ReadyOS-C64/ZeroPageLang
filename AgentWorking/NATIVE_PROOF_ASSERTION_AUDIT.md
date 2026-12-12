# Native proof assertion audit

During R66 verification, the pinned Zig C++ driver was confirmed to
define NDEBUG when invoked with `-O3`. An initial R66 native run
therefore omitted its C++ assert predicates. The harness was rebuilt with
`-UNDEBUG` and a compile-time NDEBUG rejection, then rerun before R66
acceptance. The strict run passes 464,640 actual instruction-packet
pairs and is bound to the accepted compiler by identical CLI output.
The separate 29,360,128-pair R66 matrix uses explicit failure returns.
[R66 native verification](optimization/round66-native-verification.json)

Inspection of archived native executables and sources identified five
earlier assertion-based tools whose original runs omitted checks.
All five were rerun with assertions enabled. The original artifacts
are retained for provenance.

| Round | Native proof | Verified pairs |
| --- | --- | ---: |
| 59 | Page selector range pair matrix | 1,699,840 |
| 61 | Affine reduction matrix | 469,568 |
| 62 | Grouped affine reduction matrix | 650,176 |
| 63 | Private leaf direct-call matrix | 700,800 |
| 65 | Actual masked-multiply recipe matrix | 1,277,952 |

All 4,798,336 pairs pass. R63's corrected argument-operand count is
3,026,176. The original count included 700,800 ordinary RTS next-byte
fetches from the old formal cell. Those fetches are now attributed
separately, and the original endpoint state and timing counts match.
[Strict replay provenance](optimization/native-assertion-rechecks.json)

The saved host, assembler, VICE, CLI artifact, Python callback and
same-source measurement records use separate checks. The R60 and R64
callback library returns explicit errors to Python. The independent
R65 decimal correction matrix also uses explicit checks and remains
valid. Some affected tools have additional explicit mismatch checks.
Their coverage must be described separately from the disabled assertions.

Strict reruns should preserve the exact source, binary and trace inputs,
pin the native tool command and executable, and compare current results
to independent oracles before rebinding a historical claim. For 6510
RTS, distinguish the dummy read of the next instruction byte from an
operand read. The next byte can belong to a resident cell immediately
following RTS and can move or disappear in an accepted code rewrite.
