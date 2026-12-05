# Evidence: odf-ceph-tuning-candidates-2026-06-04.md

This page is a planning page. It records candidate changes and their sources. It contains no measurement of its own.

| Statement | Source |
|---|---|
| Cluster ODF `4.20.7-rhodf`, Ceph Reef 18.x, ROKS eu-de, workload and pool | Source page header (planning doc dated 4 June 2026; research done the same day against ODF 4.20.7, Reef 18.x, Rook 1.16). Cluster name omitted on the page |
| 2.89 times IOPS lift; write p99 53 ms at 32 VMs, QD 32 | `reports/tune-sweep-rep3-virt-tune-20260604-135830.html`; see `evidence/odf-osd-resource-tuning.md` |
| Path A merge behaviour (`getCephClusterCephConfig`) | OCS operator source, `cephcluster.go`, lines 1574 and 1648 to 1656 at HEAD on 4 June 2026 (read by the earlier author; not re-fetched). **Gap: not re-verified** |
| Reef mClock default `balanced` 50/50; `high_client_ops` 60/40; HDD-shaped throttle default about 40 MiB | Source page text; Ceph mClock config reference (URL on page, not re-fetched). Gap |
| Red Hat IOThread scaling up to 4 | Red Hat Developer article, September 2024 (URL on page, not re-fetched). Gap |
| `osd_memory_target` derives from cgroup limit times ratio (0.8 balanced, 0.6 performance) | Source page text. The follow-up found the target at 4 GiB; see `evidence/odf-ceph-tuning-followup.md` |
| Multus not possible, no MachineConfigPool on ROKS | Source page text; MachineConfigPool absence also in `docs/examples/odf-osd-resource-tuning-2026-06-04.md` (Discovery 4) |
| Not-effective settings table | Source page text, with Ceph docs as cited there. No test run. Gap |
| Test plan, suite changes, open questions, cluster time estimates | Source page text. Nothing in the plan has been run as written, except Phase 1 and the Ceph-side bundle in the follow-up |
| Untested commands | The `ceph tell osd.0 config get osd_memory_target` command was run in the follow-up (Phase 0), result 4 GiB. YAML snippets for `cephConfig` were applied through the `big-osd+mclock` config, not through the snippets as written |

Wording changes: "next session" and "proposed" language became plan phases. The source's "Expected effect" lines are kept as expected effects, citing the vendor sources.
