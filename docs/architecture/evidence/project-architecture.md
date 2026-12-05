# Evidence: Understand the ROKS VM storage test suite architecture

## pipeline
- **Statement:** The script list, order and purposes (00-07, run-all.sh).
- **Source:** Script header comments in `00-config.sh` to `07-cleanup.sh` and `run-all.sh`; the script table in this page was checked against them.

## extra-scripts
- **Statement:** `08-run-pod-test.sh`, `09-preflight-check.sh`, `09-run-tune-sweep.sh`, `10-run-scale-test-tuned.sh` purposes.
- **Source:** First lines of each script (header comments).

## libraries
- **Statement:** Function names in the three library tables exist in `lib/`.
- **Source:** `grep -n '^name()' lib/*.sh`: every function in the page tables is defined in the named file. The page lists a subset; `lib/tune-helpers.sh` and the scale and queue-depth report functions are not listed.

## labels
- **Statement:** The label keys `app`, `perf-test/run-id`, `perf-test/storage-pool`, `perf-test/vm-size`, `perf-test/pvc-size`.
- **Source:** Label block in the page; run ID format `perf-${TIMESTAMP}` in `00-config.sh` line 240; glossary entry Run ID.

## error-handling
- **Statement:** Trap on INT and TERM, second signal exits at once, kubernetes name truncation.
- **Source:** `04-run-tests.sh` `cleanup_on_exit` (line 1031 onward) and `trap cleanup_on_exit INT TERM` (line 1044).

## Gaps
- The statements about timeouts of 30 s and 60 s for `virtctl ssh`, name truncation and retry back-off were kept from the earlier text; spot-checked only for `cleanup_on_exit` and the function list, not read line by line.
- The example label value and run IDs in commands now use the placeholder `perf-YYYYMMDD-HHMMSS`; no run was recorded for them.
