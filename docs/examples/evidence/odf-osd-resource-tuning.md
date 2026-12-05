# Evidence: odf-osd-resource-tuning-2026-06-04.md

Paths are in the storage-perf-tests main checkout.

| Statement | Source |
|---|---|
| Uncapped figures (118,847 and 343,107 IOPS, bandwidth, p50/p95/p99) | `results/tune-20260604-135830/qd-sweep/rep3-virt/{default,big-osd}/qd.csv` (checked row by row; run on 4 June 2026) and `reports/tune-sweep-rep3-virt-tune-20260604-135830.html` |
| Rate-capped figures (500 IOPS per VM; QD 1 and 32) | `results/tune-20260604-123923/qd-sweep/rep3-virt/{default,big-osd}/qd.csv` (file exists; values taken from the source page, not re-read) |
| Ratios (2.89, 5.0, 9.4, 1.95) | Computed from the table values; 343,107 / 118,847 = 2.89, 263.193 / 52.691 = 5.0, 283.116 / 30.015 = 9.4, 308.281 / 158.335 = 1.95 |
| 4-VM orchestration run | `results/tune-20260604-111240/` (smoke test; no data on the page) |
| Cluster description, 24 OSDs, 2 vCPU and 5 GiB baseline, allocatable vCPU | Source page "Cluster baseline" block (cluster name and API address omitted on the page). Gap: not re-queried |
| No MachineConfigPool on ROKS workers | Source page; `oc get mcp worker` output not kept. Gap |
| OCS operator `getDaemonResources` code excerpt | Source page quoting `internal/controller/storagecluster/resources.go` at HEAD on 4 June 2026. Not re-fetched. Gap |
| Reconcile lag about 30 s; 3 to 4 minute rolling restart | Source page (measured by the author during the work). Gap |
| Capacity fit arithmetic (192 + 64 vCPU; 144 + 64 vCPU) | Arithmetic from the page values |
| IBM ROVS slide claims | An IBM internal slide, not in the repository and not public. Paraphrased as in the source page. **Gap: cannot be checked** |
| Why-the-lift reasoning and limits | Source page reasoning. Not isolated by a test |
| Suite fixes (commits bac9dd0, ea16c47, 6be4d6c, 1b39803) | Referenced in the source page. Removed from the reader page because they are history. Behaviour is described instead; `lib/tune-helpers.sh` holds the code (not re-opened). Gap |
| Reproduction commands and 25 to 30 minute duration | Source page. Commands not re-run in this pass. Gap |

Wording changes: dated header, run IDs, commit links and "spoiler" style wording removed. Recommended follow-ups became "Next steps".
