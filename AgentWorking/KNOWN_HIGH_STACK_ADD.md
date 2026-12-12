# Known high byte in a stack-held word add

R93 skips the high push and pull when the saved left operand's
high byte is a known immediate. It still pushes the low byte
while evaluating the right operand. At the add, X holds the
right high byte. The compiler adds the known left high byte
with ADC immediate and retains the final A/X and arithmetic
flags. The carry from the low add feeds the high add in both
binary and decimal mode.

The pass matches a straight-line generated stack packet and
uses the existing closed-image, private-stack and scratch-alias
checks. It retains the original TXA if the right operand reads
its accumulator or flags. A scratch write can disappear only
when a later write replaces it before a read. The low sum can
use Y when the old low scratch write and the new Y value are
both dead. Module and public ABI boundaries keep their existing
lowering.

| Matched odd constant multiply | R92 PRG bytes | R93 PRG bytes | R92 Peddle cycles | R93 Peddle cycles |
| --- | ---: | ---: | ---: | ---: |
| Default | 338 | 326 | 131,524 | 126,022 |
| Managed scratch | 370 | 362 | 117,376 | 112,922 |

Both emitted binaries match the earlier hand-assembled
candidates. The matched bounded reduction and page-crossing
copy reproduce R92. The multiply profiles use the same resident
working RAM and zero-page allocations. The optimized expression
uses one fewer live stack byte during right-operand evaluation.
Later code still determines the same benchmark-wide peak. All
262 managed cases restore the ten borrowed zero-page bytes.

Peddle's ADC equations agree for both orders of all byte operands,
both carry inputs and both decimal settings. The exhaustive
check includes invalid BCD digits. The exact emitted default,
managed and VICE binaries pass 393,216 paired native runs over
all word inputs in both decimal modes. These compare registers,
stack, memory and the ordered external RAM accesses. The native
sweep saves 21 cycles per default invocation and 17 per managed
invocation. The fresh VICE probe checks all six products,
including a page-crossing destination and a masked result above
255.

The 45 targeted Peddle cases and all 849 host cases pass. The
302 corpus binaries match R92, including the 103 module and
placement controls. The 973 build tests, 74 section checks,
96 demos and both sample apps pass. VICE passes 102 fresh
steps. The 97 standard plans and 30 other focused inputs match
prior executions.

[Calibration](optimization/round93-calibration.json) ·
[Managed calibration](optimization/round93-managed-calibration.json) ·
[Native checks](optimization/round93-native-verification.json) ·
[VICE checks](optimization/round93-vice-verification.json) ·
[Build verification](optimization/round93-build-verification.json)

## Carry into a known-zero high byte

Two remaining masked-product shifts move the low byte through Y
while rotating a proved-zero high byte in X. The prototype
branches on the low shift's carry and uses INX on the set path.
The low byte stays in A. Both multiply profiles save four PRG
bytes and 3,406 cycles. Each passes 262 source-oracle inputs
and 131,072 paired native runs. A production rewrite needs a
reaching X=0 proof, dead carry and N/Z at the join, and a private
branch label. The savings depend on branch placement and which
path executes. [Prototype evidence](optimization/round93-zero-rotate-prototype.json)
