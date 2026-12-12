# Late closed-CFG single-call inlining: R199 design, not shipped

The R199 probe establishes a measured candidate: nested static293→289B,
1,930,261→1,801,813 aggregate cycles, lifecycle hardware peak6→4B. All225 result/
protocol cases pass; this is not yet a source/ABI/hardware-lifetime certificate.
The compiler remains R198. The next increment implements and proves the pass.

Requirements:

1. Preserve the existing early straight-line inliner and its decisions. Add a
   late opt-in internal API after the current passes, where bodies have already
   shrunk. Do not add a source setting or CLI optimization flag. Start with
   single-call private static functions; explicit frame policies remain roots,
   and public/module/DLL/placement entries remain protected.
2. Admit a single final RTS and a closed internal CFG with unique labels. Every
   branch/jump target must be inside the moved body. Reject outside entries,
   address-taken interior labels, fallthrough, recursion, other calls, mode/SP
   observation and unsupported operands. New branching bodies must have no
   PHA/PLA/PHP/PLP, TSX/TXS or other hardware/SP operation. Existing straight-line
   stack packets remain on the original path; broader CFG/stack support is a
   later extension, not implicitly safe.
3. Move the one body and delete its one call/return pair while retaining exact
   instructions, labels and source markers. One physical call site means no
   label cloning/renumbering. Keep every static frame, source parameter/local
   width, allocation, reservation and real data memory access. Charge exact
   caller branch-span growth without spending unrelated callee deletion bytes.
4. Use complete image and hardware-observer gates for the late API, including
   source literal/pointer/ASM/test/native observation. Existing early weaker
   local-shrink predicates are not automatic permission for new hardware-call
   removal. Private Y is not newly masked; raw A/X/Y/P must agree.
5. Independently bind the removed real JSR and single RTS, closed CFG entries,
   moved operations/operands and static geometry. Preserve logical call entry/
   return observations using individually anchored actual CPU state in the
   inlined body. Never supply a CPU value from a source shadow. Complete typed
   source publications and full formal high bytes remain checked.
6. Keep physical CFG ownership separate from logical inline context. Existing
   inline_begin/end markers can nest: old workload_mix aliases still have
   logical caller workload_update after that body moves into workload_run.
   Do not globally change physical scopes used by branch/liveness proofs.
7. Extend the strict source engine only with exact certificates for this erased
   call pair. Root/caller/final SP remain exact; logical callee SP may differ by
   precisely the deleted two-byte return frame only where proven unobservable.
   The old two physical return cells must retain correct identity/value until
   its RTS. Normalize no arbitrary hardware page. Permissions for those exact
   freed cells must expire on real writes/reads, and common real calls retain
   aligned return-byte identities after excluding the erased call from serial
   numbering. Retain all unrelated hardware events and active bytes.
8. Add regressions for outside entries, live/native hardware/CPU observers,
   public/configured roots, recursion, multiple calls/returns, unsupported body
   operations, unbalanced/nested inline contexts and short-branch overflow.
   Negative proof mutations must include missing call/frame permission, wrong
   actual source register/high snapshot and an extra real physical stack event
   preserving final CPU. Do not relax checks to make the prototype pass.
9. Measure actual full pipeline output for all20 private profile groups and345
   corpus inputs against R198 final artifacts/compiler169e24fc…. Prototype
   numbers are a ceiling until the final pass, guards and full proof are run.
   Full host/source proofs precede the next focused VICE batch. Keep detailed
   size, cycles, branch-page effects, working RAM, ZP and software/hardware usage.
10. After this lands, use new output to choose broader alias/data coalescing or
    true carried4*i/salt recurrence. Carried state still needs typed reconstruction
    of existing i/2i/4i source events and an explicit target cost calculation.

The prototype and drivers are frozen under build/opt-after/round199 and
AgentWorking/optimization/round199-*.zig/.py. Temporary src shims were removed.
Do not install or treat the prototype as a verified compiler. Main thread only.
