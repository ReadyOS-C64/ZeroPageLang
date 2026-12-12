# Next optimizer work on temporary values and private scratch

Use [R302](WORD_LOOP_LAYOUT_R302.md) as the baseline. Keep the eight
static and stack pairs, XOR, decimal callers, application checks and
module sidecars. Repeat the [assembly trial](optimization/round302-expression-probe.py)
before comparing compiler results.

1. Remove TAX, PLA, PHA, TXA before a high-byte push when A already
   holds the high result, the low byte stays on the stack and a new
   load kills X and NZ. Prove uninterrupted execution, stack ownership
   and unchanged SP, live bytes and final state.
2. Send subtraction results straight to private scratch. Show that
   the earlier low-byte store cannot affect the second operation and
   that the new high-byte store reaches the same slot. Prove Y for
   indexed frames and check decimal flags, pointer bounds, stack
   traffic and page costs. The combined trial reduced expression
   cycles by 11.27% static and 10.63% stack.
3. Broaden whole-program admission beyond R291's counted records.
   Extract reusable bounded read and write effects and measure against
   both games and the spreadsheet. Keep escaping pointers, unknown
   calls and observers out.

Compare R137 and prior-round results separately. Keep R274 provisional.
Run Peddle before settled VICE.
