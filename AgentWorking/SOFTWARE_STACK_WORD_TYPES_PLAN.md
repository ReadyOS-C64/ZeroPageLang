# Close stack word comparison and declared-return gaps

Implemented and verified in R146. See `SOFTWARE_STACK_WORD_TYPES.md` and
`optimization/round146-word-types.json` for costs, frame boundaries and proof.
The next increment removes private stable comparison staging against that
correct baseline; the original design below records the repair requirements.

R145's context/load/store optimization is verified. A separate probe finds
preexisting stack behavior that differs from static functions:

- `same(@as(u16, 0x0100), 0)` reports true because the comparison ignores high
  bytes. `less(0x0200, 0x0101)` also reports true instead of false.
- A function declared to return u16 but returning its u8 parameter emits only
  A. In the reproducer, returning 255 produces $01FF because X is unconstrained.
- Signed ordering in a stack function is accepted even though the documented
  subset rejects it. Both R144 and R145 accept the signed probe.

The frozen observations and static contrast are in
`optimization/round145-existing-word-width-defects.json`; sources are
`round145-word-width-probe.zp64`, `round145-word-width-static.zp64` and
`round145-signed-order-probe.zp64` in that directory. This is the next
correctness increment before more operand specialization.

1. Apply existing comparison validation to every stack comparison path.
   Preserve byte/bool/enum equality and unsigned byte ordering, implement
   supported word equality and unsigned ordering across both bytes, and keep
   signed ordering explicitly rejected for i8 and i16. Test operators both
   as boolean values and as if/while conditions. Keep scratch labels separate
   from structural label counters.
2. Emit returns in the declared function type. Match frame planning's expected
   return width to emission, including arithmetic scratch requirements, so
   implicit supported unsigned widening cannot read a neighbor or underreserve
   scratch. Keep fitting literals, explicit narrow-then-wide casts and current
   unsupported cast rules. Audit byte-returning calls, supported enum/pointer
   contexts and signed storage without adding signed widening semantics.
3. Add tests before/with the fixes: equal low bytes with different high bytes,
   values around $00FF/$0100 and $7FFF/$8000, all unsigned relational operators,
   byte and word source expressions returned as words, and signed rejection
   fixtures with the required diagnostic marker. Use independent full-byte
   and full-word oracles and paired static/stack cases. Preserve recursion's
   operand saves and R145's known/unknown frame-context proof.
4. Measure correctness costs against R145. Hidden scratch can change complete
   frame sizes, so verify caller links, inferred FP offsets, exact fits,
   overflow, live/written/reserved RAM and module export metadata together.
   Keep all six ABI benchmarks and saved pre-optimization/prior-round reports.
   Run the full host suite and focused VICE for affected programs.

Then specialize remaining `(FP),Y` arithmetic and comparison operands with the
existing frame-address proof. High-byte page-literal loads and RHS ADC/SBC/CMP
operands still use relative addressing. Audit internal Y consumers, carry,
low-result N/Z and scratch ownership before changing them. Keep frame/data/ZP
storage fixed unless a separately measured tradeoff justifies a change.
Calibrate matching workloads against pinned external compilers after these
material body improvements; retain controlled ZeroPage baseline comparisons.
