# Evidence: Look up the fio profiles in the storage test suite

## jobs
- **Statement:** Job names, patterns, block sizes, iodepth and numjobs in the six job tables.
- **Source:** The six `fio-profiles/*.fio` files, compared line by line for job name, `rw`, `bs`, `iodepth`, `numjobs`, `fsync`, `rwmixread`. iodepth 32 and numjobs 4 are the defaults `FIO_IODEPTH` and `FIO_NUMJOBS` in `00-config.sh` lines 187-188.

## fixed-bs
- **Statement:** db-oltp, app-server and data-pipeline are fixed-BS.
- **Source:** `FIO_FIXED_BS_PROFILES` in `00-config.sh` line 205.

## seventh
- **Statement:** `mixed-70-30-rated.fio` is used by scale-test mode with an IOPS cap.
- **Source:** Header of `fio-profiles/mixed-70-30-rated.fio`; `04-run-tests.sh` lines 172, 415, 793.

## removed
- **Statement:** Three "compare pools" predictions were removed (EC sequential reads, rep3 WAL latency, EC on data-pipeline).
- **Source:** They were untested expectations with no cited source.

## Gaps
- The real-world analogy lists and "What to Look For" guidance are interpretation kept from the earlier text, not measured.
