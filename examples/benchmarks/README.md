# ZeroPage optimizer benchmarks

The paired examples use first-class calling conventions and memory arenas. Compare each current compiler against the saved previous compiler on identical full-width inputs before comparing compilers.

| Family | Static / stack source | What it measures |
| --- | --- | --- |
| Affine sums | `loops/affine_sum_additions_{static,stack}.zp64` | Repeated full-word sums and loop/address work |
| Mixed comparison | `loops/mixed_compare_{static,stack}.zp64` | Parameter/call overhead and mixed comparison work |
| Division | `arithmetic/divide_{static,stack}.zp64` | Full-word parameter wrappers calling one common static 16-round source engine |
| Word calling contexts | `calls/word_sum_{static,stack}.zp64` | Full-word addition in direct and nested real parameter calls |
| Word expression contexts | `calls/word_expression_{static,stack}.zp64` | Nested full-word arithmetic with multiple incoming software-frame bases |

The division pair imports the unchanged Spreadsheet number module and reads runtime input words from C100/C102. It writes `(a / b) + 1` and `(b / a) + 1`, wrapping at 16 bits, to C110/C112; denominator zero follows the engine's FFFF result. The stack wrapper reserves a 256-byte arena at C8F9 with SP E0 and FP E2. Both retain their actual inner engine call. Stack word shifts/bitwise expressions remain unsupported; the common division engine is static in both variants.

Run `python3 scripts/verify_word_funnel.py --before PATH --after PATH --output DIRECTORY` from the repository root for normal CLI before/after division measurements. Evidence includes loaded and working size, declared and actual stack usage, hardware peak, ZP use, full-state Peddle pairs and adverse opcode controls. See `AgentWorking/WORD_FUNNEL_R263.md` for the measured R263 results and limits.
