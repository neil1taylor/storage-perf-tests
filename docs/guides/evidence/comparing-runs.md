# Evidence: comparing-runs.md

| Statement | Source |
|---|---|
| `--compare <id1> <id2>` writes `reports/compare-<id1>-vs-<id2>.html` | `06-generate-report.sh`, lines 31 to 38 and 519 |
| CSV input is `reports/results-<RUN_ID>.csv` | `05-collect-results.sh` line 44; `06-generate-report.sh` lines 507-508 |
| Join key is pool, VM size, PVC size, concurrency, profile, block size | `06-generate-report.sh` load_csv function (`storage_pool`, `vm_size`, `pvc_size`, `concurrency`, `fio_profile`, `block_size`) |
| Eight metrics; duplicate keys are averaged | same function: `read_iops`, `write_iops`, `read_bw_kib`, `write_bw_kib`, `read_lat_avg_ms`, `write_lat_avg_ms`, `read_lat_p99_ms`, `write_lat_p99_ms` |
| Changes under 1% count as unchanged | `06-generate-report.sh` line 231 (`Math.abs(d) < 1`) |
| Diagram: items 1 and 2 are Step 1 (script) and Step 2 (HTML report); the two CSV files are grey because earlier runs made them | diagrams/comparing-runs.json |

Changes in the rewrite pass: example run IDs with dates were replaced by `<BASELINE_ID>` and `<CANDIDATE_ID>`; the duplicate "Before you begin" heading was renamed; "Where these come from" added.

Gaps: the "Expected output" block and the listed `reports/results-*.csv` lines are example output from the earlier page; not re-run. The statement that the run-to-run variance of 1 to 3 percent is normal has no source in this repository.
