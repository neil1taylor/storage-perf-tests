# Evidence: latency-patterns.md

| Statement | Source |
|---|---|
| Latency ranges in the "Big Picture" table and the diagram labels | Ranking benchmarks: `../../ranking-perf-20260228-164717.html` and `../../compare-perf-20260228-164717-vs-perf-20260227-203655.html` (measured 27 and 28 Feb 2026) |
| Four latency profiles | same files |
| Diagram: items 1 to 4 are the four backends; the test VM is grey | diagrams/latency-patterns.json |
| 48x write penalty with `volumeMode: Filesystem`, about 700 to 34,000 IOPS | Page text. The write latency investigation report is not in this repository (see the page's Next steps), so this figure cannot be traced to a file here. |

Gaps: figures such as 186K random IOPS and 21.7 GiB/s for rep3-virt, 451 ms p99 for EC, and "p99 about 1.5 to 2 times average" for File CSI were checked only by searching the ranking HTML for "186"; the others were not located.

## 29 December 2026: figures rewritten from the ranking runs

| Statement | Source |
|---|---|
| Latency, IOPS and throughput figures on the page and diagram | `../../examples/ranking-report-example.html` (run perf-20260227-203655) and `../../ranking-perf-20260228-164717.html` (run perf-20260228-164717) |
| VM size, disk size, queue depth, job count, run time | the methodology text and `test_config` in the two reports |
| Volume mode per backend | `get_volume_mode_for_pool` in `../../../lib/vm-helpers.sh` |
| `rep3` and `rep3-virt` StorageClasses | `get_storage_class_for_pool` in `../../../lib/vm-helpers.sh` |
| Pool CSI default 40,000 IOPS | `POOL_CSI_*` settings in `../../../00-config.sh` |

The figures the page held before this date (for example 186,012 random IOPS and write averages of 36 to 87 ms) match neither report. The 48x volume mode figure was removed because no file in the repository shows it.
