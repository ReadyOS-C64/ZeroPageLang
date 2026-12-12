# Source-policy workload proof

Both phases pass nine fixtures and 6,809 independent kernel oracle calls.

The actual compiled sources are `zero_page_oscar64_*.zp64`, identical between phases. Original adjacent sources are only enumeration/oracle references; corrected reports and manifest retain both source hashes. Compilers, sources and complete PRGs are frozen and hash-checked. No shared compiler, fixture, build/emu or accepted-report files changed.

Before compiler SHA-256: `4af8e01b89d602ddc73364fe316ecbe17f74af9962926764811b694dba327def`.
After compiler SHA-256: `2c620f4d4f7e7dc39d9ba16afcbd028e27d2e4c6edfc094f696a6e7a16a0305c`.

## Complete entry versus body cycles

All full-entry assertions continue beyond the pass hook through normal cleanup and stop immediately before the final top-level RTS. All unclaimed and borrowed BASIC bytes retain their seeded values. Test hook costs are excluded throughout. Lifecycle overhead includes entry and cleanup, including the inner main RTS, but excludes the final top-level RTS.

| Source | Before body/full | After body | Enter | Leave | After full | Full delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| zero_page_oscar64_active_index_chain | 12482 | 12161 | 274 | 166 | 12601 | +119 |
| zero_page_oscar64_bounded_reduction | 146643 | 130000 | 382 | 226 | 130608 | -16035 |
| zero_page_oscar64_bounded_relations | 25827 | 25484 | 274 | 166 | 25924 | +97 |
| zero_page_oscar64_odd_constant_multiply | 31918 | 28135 | 328 | 196 | 28659 | -3259 |
| zero_page_oscar64_page_cross_copy | 707136 | 679953 | 328 | 196 | 680477 | -26659 |
| zero_page_oscar64_records_aos | 168542 | 146990 | 328 | 196 | 147514 | -21028 |
| zero_page_oscar64_records_soa | 11885 | 11172 | 76 | 59 | 11307 | -578 |
| zero_page_oscar64_short_scalar_calls | 2043 | 1894 | 328 | 196 | 2418 | +375 |
| zero_page_oscar64_wide_index_rebase | 760492 | 733319 | 220 | 136 | 733675 | -26817 |

The normal hook-aware host runner stops at the pass hook and includes entry but excludes subsequent cleanup. Thus the short-call host row is 2,222 cycles; its complete entry/normal-exit row is 2,418. Its body itself improves 2,043→1,894. Both costs are relevant and are retained.

## Direct kernel calls

These deliberate binary-mode direct calls exclude lifecycle and final top-level RTS costs. Each phase uses exactly the same deterministic input cases and independent Python results/full RAM-window oracles. Aggregate averages are not worst-case guarantees; the raw proof retains minimum/maximum totals.

| Kernel | Cases | Before average cycles | After average cycles | Change |
| --- | ---: | ---: | ---: | ---: |
| active_index_chain:walk | 27 | 425.000 | 425.000 | +0.00% |
| bounded_reduction:exits | 256 | 1330.957 | 1330.957 | +0.00% |
| bounded_reduction:grouped | 768 | 90251.773 | 79541.773 | -11.87% |
| bounded_reduction:rolled | 768 | 91857.000 | 81147.000 | -11.66% |
| bounded_relations:countRelations | 45 | 1635.600 | 1635.600 | +0.00% |
| odd_constant_multiply:masked | 262 | 2077.000 | 1816.000 | -12.57% |
| odd_constant_multiply:times10 | 262 | 637.000 | 556.000 | -12.72% |
| odd_constant_multiply:times3 | 262 | 637.000 | 556.000 | -12.72% |
| odd_constant_multiply:times5 | 262 | 637.000 | 556.000 | -12.72% |
| odd_constant_multiply:times7 | 262 | 662.000 | 575.000 | -13.14% |
| odd_constant_multiply:times9 | 262 | 637.000 | 556.000 | -12.72% |
| page_cross_copy:copyWindow | 30 | 22167.000 | 21139.000 | -4.64% |
| short_scalar_calls:caller | 1536 | 254.000 | 237.000 | -6.69% |
| short_scalar_calls:choose | 1536 | 257.000 | 241.000 | -6.23% |
| short_scalar_calls:ordered | 256 | 229.000 | 213.000 | -6.99% |
| wide_index_rebase:fill | 5 | 46367.000 | 44319.000 | -4.42% |
| wide_index_rebase:indexBytes | 5 | 49951.000 | 47903.000 | -4.10% |
| wide_index_rebase:retainLast | 5 | 28759.000 | 28245.000 | -1.79% |

Artifacts: `manifest.json`, `before-proof.json`, `after-proof.json`, `kernel-comparison.json`, `entry-proof.json`, raw verifier logs and paired PRG/map/assembly/label files.
