# Evidence: vsan-reference/README.md

| Statement | Source |
|---|---|
| Rate cap 500, SLA 5 ms, capacity 21 VMs, 20,958 IOPS, 4.29 ms, breach at 26 VMs 36.96 ms | `docs/examples/vsan-reference/raid5-ftt1/ramp-summary.json` (run_id odf-parity-20260528-101735, timestamp 2026-05-28T10:06:19Z) |
| 32 VMs gives 200.28 ms | Source README text; `ramp.csv` in the same folder (not opened to confirm) |
| Ramp 1 to 32 with backfill at 21 and 26; prefill and start barrier | Source README text. **Gap: not re-checked against sister project scripts, which are outside this repository** |
| ramp.csv nine columns, ramp-summary.json twelve keys | The two files in `raid5-ftt1/` (summary shows twelve keys, none of `storage_class`, `cluster_description`) |
| Regeneration command | Source README text. Command not run in this pass. **Gap: untested** |
| Sister project path and source directory | Source README text |
| An earlier 1,000 IOPS per VM and 8 ms capture was removed from the page | It was a history note in the source README (kept in git history) |
