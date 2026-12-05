# Evidence: odf-cluster-comparison.md

| Statement | Source |
|---|---|
| Cluster infrastructure, StorageCluster, encryption, CSI, failure domain, CRUSH trees, pools, CephBlockPool CRDs, CephFilesystems, StorageClasses, health, OSD distribution | Cluster inspection by the original author on 16 March 2026 (`oc` and Ceph tools output). The raw inspection output is not stored in the repository. **Gap: tables not re-checked against a live cluster** |
| MZ, SZ cluster names and unmanaged_sz = `szocp` | Source page header (`ocp-virt-mz-cluster`, `ocp-virt-420-cluster`, `szocp`); names omitted on the page |
| MZ composite ranking, key deltas | MZ run `perf-20260228-164717` (28 Feb 2026) and SZ run `perf-20260227-203655` (27 Feb 2026): `docs/compare-perf-20260228-164717-vs-perf-20260227-203655.html`, `docs/ranking-perf-20260228-164717.html`, `reports/` copies. Tables taken from the source page; not re-computed. Gap |
| `rep3-virt` MZ row unreliable (missing random-rw 4k, 0-byte fio JSON) | Source page text. Marked with an asterisk on the page |
| EC write p99 117 ms (SZ) to 332 ms (MZ), 2.8 times | Source page text; arithmetic 332 / 117 = 2.84 |
| Inter-AZ latency 0.5 to 2 ms RTT | Source page text. No IBM source cited. Gap |
| Read affinity serves reads from the local zone | Setting `csi.readAffinity.enabled: true` read in the cluster inspection; the effect is the source page's claim, supported by the read IOPS within 3.5 percent. |
| CRUSH and failure-domain behaviour on ROKS | `CLAUDE.md` section "Failure domain and CRUSH topology" |
| EC pools needing more than 3 failure domains are skipped | `CLAUDE.md` section "EC pool constraints" |
| PG counts and autoscaler explanation (0.49 to about 0.38 ratio) | Source page text |

Wording changes: date, run IDs and cluster names removed. "CONFIRMED" tags became headings that state the result. "Yet" and "just scaled" wording became plain statements. The OSD uptime row (12 minutes against 4 days) was removed because it is a state of the cluster during the check, not a property.
