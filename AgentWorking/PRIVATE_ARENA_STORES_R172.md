# R172: remove unread private software-arena stores

R172 extends R171's source-owned dead stores to fixed private stack locals.
The compiler removes only plain STA/STX/STY writes to complete unread scalar
locals. It retains their computations, register/flag results, source frame
allocation, parameters, saved links, compiler scratch and return handling.
The source language, first-class memory/calling-convention declarations and
module/DLL ABI do not change.

| Original primary workload | PRG bytes R171 → R172 | Peddle cycles R171 → R172 | Cycle reduction |
| --- | ---: | ---: | ---: |
| Static branch | 329 → 329 | 1,520,053 → 1,520,053 | 0% |
| Static leaf | 251 → 251 | 1,191,365 → 1,191,365 | 0% |
| Static nested | 323 → 323 | 2,260,053 → 2,260,053 | 0% |
| Stack branch | 346 → 346 | 1,633,029 → 1,633,029 | 0% |
| Stack leaf | 285 → 279 | 1,583,135 → 1,497,375 | 5.42% |
| Stack nested | 441 → 411 | 3,893,136 → 3,464,976 | 11.00% |

Default-entry stack leaf/nested have the same improvements. Default static
branch/leaf/nested remain 268/221/315 bytes and 1,479,919/1,268,125/2,657,805
cycles. Expression-chain static/stack remain 247/275 bytes and
1,127,045/1,400,895 cycles. All fourteen source hashes are retained. These
are internal before/after comparisons; no external compiler is re-ranked.

Stack leaf/nested actual written high-water falls 6→4 / 19→17 bytes. Allocated
frame peaks remain 7/20; the primary arena remains 256 bytes at C800. Hardware
stack peaks, resident working RAM and ZP use/reservations are unchanged. This
pass saves code and writes, without reclaiming allocated storage.

The saved 344-program corpus loses 60 bytes and 2,464 cycles across four
programs; no image grows or measured program slows. The original 321-program
R137 baseline now saves 4,616 bytes and 63,886 cycles cumulatively. Keep these
corpus totals separate from long-running benchmark matrix totals.

## Ownership and fallback

`arena_local_stores.zig` plans actual typed source frames and real code owners.
It needs a singleton entry FP and fully allocated entry SP, then checks the FP
at every store. An absolute address alone cannot establish slot identity.
Only local bool/byte/word/usize/enum slots qualify. The complete byte range
must fit the frame and proved arena domain. Numeric address bounds do not
implicitly grant source ownership.

Every retained memory footprint is checked against the complete object. Reads,
RMWs, indirect writes, another owner's writes, mixed FP contexts, unvisited or
unknown accesses and unsupported effects keep the stores. Symbolic ordinary
resident objects must be independently disjoint. Public exports beyond main,
modules/DLLs, placements, source image/arena/hardware observers and recursion
retain conservative fallback. Main's uninitialized entry FP does not qualify.

The primary nested target is exactly the planned geometry: update FP C800,
frame 11, delta offsets 4–5 and right 8–9; mix FP C80D, frame 7, adjusted 4–5.
The live left slot and C80B/C80C saved link remain. Ten removed stores save
thirty bytes / forty cycles per iteration. Leaf removes two stores / eight
cycles per iteration. Zero-byte assignment comments retain source identity
without introducing labels or perturbing source-structure counters.

## Verification and costs

Seven new tests cover ownership, either word half's read/RMW, unknown aliases,
foreign writers, wrong/mixed/temporary FP, insufficient allocation, public and
physical observers, disjoint indirect reads and exact-fit page-crossing frames.
The final build passes 1,186 Zig tests and fourteen report tests. Full host
coverage is 229 language pass / 571 compile-fail / 9 runtime-fail / 109 smoke;
74 section-marker fixtures pass.

The native comparator supports preexisting static assignment comments in both
images and new arena assignments. It independently obtains typed slots from
source frame plans, annotates both assemblies with test-only zero-byte labels
and requires byte-identical PRGs. All other instructions are structurally
identical. Actual old stores and new register values must yield identical
ordered assignments for the actual active source activation. It compares raw
JSR/RTS state, typed parameters, initialized source locals, returns, links,
caller prefixes, source writes and selected logical values at call boundaries.
Architectural memory reads are checked separately from 6502 dummy bus reads.

Final arena differences require a specifically certified actual old last write
and equal new logical assignment, including owner, byte, activation and value.
A virtual assignment is never counted as an actual RAM write. Every other
arena byte is exact, including inactive frames; there is no inactive-arena mask.
Full-main/boundary traces use the same independently validated source bindings
and preserve precise last-writer checks and normalized actual JSR return bytes.
Positive execution evidence includes 6,397,952 compiler/source/ABI pairs,
5,517,312 raw arithmetic pairs and 69,632 supplementary branch-entry pairs
(11,984,896 total). Five source-value/ownership mutations and one branch-entry
threshold mutation are detected. Sixteen original-main and twelve boundary
pairs, fifteen independent timing traces and the focused two-step VICE plan
also pass. The report retains all inputs, raw evidence and SHA inventories.

Host Debug compilation has a measured cost: small stack examples are roughly
5–8% slower in the alternating local samples, while static examples and the
large spreadsheet control are close to unchanged. These are subprocess wall
times under concurrent verification load, not a statistical host-performance
guarantee. Raw samples are retained. Peddle target cycles are independently
measured, with the benchmark gains accounted for by the removed stores.

Reference rationale remains the R171 pinned Oscar64 backward-use/dead-write
and Prog8 alias-aware cleanup review. No upstream implementation is copied.
The new step is precise source/frame ownership and value proof for ZeroPage's
software calling convention.

Frozen compilers: R171 `d8d625a1f6f8544eac83ab5f17f4fbba99d8c8e06ddf2821dcf1c9e5a9277e40`;
R172 `c04f7fd4a14f5245ed1f786516185c4a87fa0c95b631cb520128226b0e78df9d`.
Raw evidence lives under `build/opt-after/round172/`; durable reports, source
harnesses and the isolated patch are under `AgentWorking/optimization/round172-*`.

Next measure storage reclamation for already unread static locals, then
per-store backward memory liveness and dead arithmetic producers. Keep the
new logical assignment proof and all public/observer fallbacks when choosing
one of those next increments.
