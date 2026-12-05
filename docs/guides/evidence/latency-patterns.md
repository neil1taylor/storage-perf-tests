# Evidence: latency-patterns.md

| Statement | Source |
|---|---|
| Latency ranges in the "Big Picture" table and the diagram labels | Ranking benchmarks: `../../ranking-perf-20260228-164717.html` and `../../compare-perf-20260228-164717-vs-perf-20260227-203655.html` (measured 27 and 28 Feb 2026) |
| Four latency profiles | same files |
| Diagram: items 1 to 4 are the four backends; the test VM is grey | diagrams/latency-patterns.json |
| 48x write penalty with `volumeMode: Filesystem`, about 700 to 34,000 IOPS | Page text. The write latency investigation report is not in this repository (see the page's Next steps), so this figure cannot be traced to a file here. |

Gaps: figures such as 186K random IOPS and 21.7 GiB/s for rep3-virt, 451 ms p99 for EC, and "p99 about 1.5 to 2 times average" for File CSI were checked only by searching the ranking HTML for "186"; the others were not located.
