# Evidence: running-tests.md

| Statement | Source |
|---|---|
| Diagram: stages 1 to 5 match Steps 1 to 5; Step 6 (clean-up) is not drawn | diagrams/running-tests.json |
| Step 4 writes `reports/results-<RUN_ID>.csv` and `reports/summary-<RUN_ID>.csv` | `05-collect-results.sh` lines 44 and 50 |
| Step 5 writes `reports/report-<RUN_ID>.md`, `.html`, `.xlsx` | `06-generate-report.sh` lines 650-681 |
| Run ID format `perf-<TIMESTAMP>` | `00-config.sh` line 240 |
| Test progress lines `[pool] Test n/m: ...` | `04-run-tests.sh` line 1384 |

Corrected in this pass: the earlier page named the report files `perf-<id>-results.csv`, `perf-<id>-dashboard.html` and so on. The scripts write the names above. The invented sample output for Steps 4 and 5 was replaced by a description of what the scripts log. Example run IDs with dates became `<RUN_ID>`, `<BASELINE_ID>` and `<CANDIDATE_ID>`.

Gaps: the Step 1 and Step 3 sample output blocks and the duration estimates ("about 1 hour for bare metal", "about 1.5 hours for VSI") come from earlier runs and were not re-measured. The Slack webhook example was not run.
