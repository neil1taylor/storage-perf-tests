# Evidence: understanding-results.md

| Statement | Source |
|---|---|
| Result directory tree `results/<pool>/<vm-size>/<pvc-size>/<concurrency>/<profile>/<block-size>/` | The page's earlier text; the path is built in `04-run-tests.sh` (not located by line) |
| CSV columns | `lib/report-helpers.sh` line 67 (CSV header) |
| Dashboard, Markdown and XLSX files are `reports/report-<RUN_ID>.html`, `.md`, `.xlsx`; ranking report `reports/ranking-<RUN_ID>.html` | `06-generate-report.sh` lines 650-681 |
| Diagram: items 1 to 4 are the CSV and the three reports; raw JSON and `05-collect-results.sh` are grey | diagrams/understanding-results.json |
| HCIBench comparison parameters | https://flings.vmware.com/hcibench (cited on the page) |

Corrected in this pass: the earlier page said `open reports/perf-*-dashboard.html`; the script writes `report-<RUN_ID>.html`. "Our" became "the suite's".

Gaps: the first-boot times in the "Why File CSI Tests Take Longer" table (12 to 13 s, 24 to 25 s, 46 s, 57 s) and the 9 to 14 minute File CSI test time have no source file in this repository; they come from earlier lab observations. The "Chart.js" and "four charts" statements about the dashboard were not re-checked against the generated HTML.
