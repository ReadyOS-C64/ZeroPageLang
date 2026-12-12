# X value forwarding

R28 accepted production pass. The final acceptance record and measurements are
in OPTIMIZATION_FINDINGS.md; raw proof scope is in optimization/round28-native-SUMMARY.md.

The existing argument passes can leave a high-byte reload immediately before a
call, even when X still contains that byte. Track canonical byte identities for
A and X within source-function basic blocks. LDX/STX establish X's identity;
TAX may copy an established A identity. Replace a direct LDA with TXA only when
its ordinary visible-RAM byte is proved equal to X. Both set the same A/N/Z and
preserve X/Y/C/V/I/D/SP, including decimal mode. The replacement saves two
instruction bytes and two cycles before ZP allocation; a later ZP load would
have had a different cost.

Whole frames must fit below $a000 or in $c000–$cfff, with the shared storage
model proving owned RAM at or above $0200. A write to RAM under visible ROM
cannot establish a later ROM-read value. Known direct byte writes preserve
facts only for canonical disjoint locations. Alias writes invalidate both
register identities as needed. Unknown, indexed, indirect, numeric, device and
stack effects reset facts. Calls, branches, labels, comments, blank lines and
unknown instructions end a tracked block. Opaque ASM bytes stay exact and both
ASM boundaries reset facts; independent ordinary blocks outside ASM can still
benefit. Relocated modules and explicitly placed programs keep their prior path.

Run after scalar argument rewriting and existing value cleanup, before boolean
materialization, CFG dead values, private capture stores/data and ZP allocation.
Forwarding a high capture load can make its former STX unread. The existing
byte-level private-storage proof, rather than the X pass, authorizes removing
that write and its eventual empty word. Source/formal writes stay intact.

Verification must observe actual intermediate buffers. Final assembly has
already passed CFG/store/data/ZP transforms and cannot establish the original
X fact. A private coherent copy of the real CLI records pre-X, post-X,
post-CFG/pre-DSE and pre-ZP buffers, with an exact instrumentation diff and source
hash inventory. Every trace PRG must equal the pinned production compiler's
complete PRG before its stages count as evidence. Independently validate X/RAM
identities, recompute private byte read masks, and validate actual map-derived
ownership, lifecycle and pointer bindings before normalizing generated text.
Native probes compare raw CPU state, source/formal objects and all still-read
private bytes; approved unread compiler bytes alone may disappear.
