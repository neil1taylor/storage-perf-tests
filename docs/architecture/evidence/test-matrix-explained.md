# Evidence: Count and filter the storage test suite's test matrix

## dimensions
- **Statement:** The six dimensions and their default values.
- **Source:** `00-config.sh` lines 104-123 (VM_SIZES, PVC_SIZES, CONCURRENCY_LEVELS), 201-219 (FIO_BLOCK_SIZES, FIO_FIXED_BS_PROFILES, FIO_PROFILES), 133-147 (ODF_POOLS: 11 entries including rep1).

## quick
- **Statement:** Quick mode: small VM, 150Gi, concurrency 1, block sizes 4k and 1M, profiles random-rw and sequential-rw.
- **Source:** `04-run-tests.sh` lines 135-143.

## overview-rank
- **Statement:** Overview runs 2 tests per pool; rank runs 3 tests per pool at 60 s runtime on a medium VM with a 150Gi PVC.
- **Source:** `04-run-tests.sh` lines 145-165.

## rank-duration
- **Statement:** About 8.5 minutes per pool for rank mode.
- **Source:** `CLAUDE.md` line 170 ("~8.5 min/pool"). No recorded run is cited here.

## counts
- **Statement:** Permutation arithmetic: 12 per combination (3 variable-BS profiles x 3 block sizes + 3 fixed); 14 pools gives 4,536; 11 ODF pools gives 3,564.
- **Source:** Computed from the dimension values above.

## Gaps
- The group-lifecycle step list, the results directory tree and the dry-run output list were kept from the earlier text and were not re-run.
- Earlier text counted 10 ODF pools; `00-config.sh` lists 11 (rep1 added). The page now states 11.
