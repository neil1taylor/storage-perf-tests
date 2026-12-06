# Evidence: szocp-cluster-baseline.md

| Statement | Source |
|---|---|
| Cluster infrastructure, ODF/Ceph configuration, resource profile table, node utilisation, CRUSH topology, pools, StorageClasses | Cluster inspection by the original author on 18 April 2026 (`oc` and Ceph tool output; cluster `szocp.demosz.cloud`). Raw output is not stored in the repository. **Gap: not re-checked against a live cluster** |
| Resource profile values (Lean, Balanced, Performance) | Source page table. Balanced matches `docs/examples/odf-osd-resource-tuning-2026-06-04.md` (2 vCPU, 5 GiB) when limits are read. The page keeps the source request values (1 CPU request, 2 CPU limit). Gap: not re-verified against ODF docs |
| Slow OSD heartbeat warning and StorageCluster `Progressing` at inspection | Source page text from the inspection |
| File CSI stale kubelet state, symptoms, fix | Source page text. The fix command was run on 18 April 2026 per the source. Gap: no log kept |
| Pod-level baseline figures (116,196 read IOPS, 1.07 ms, etc.) | Source page text. Run `perf-20260418-130100`: `results/perf-20260418-130100.log` confirms the settings (pool rep3-virt, 60 s runtime, 10 s ramp, iodepth 32, numjobs 4) and the three profiles. The result files and CSV for this run are not in `results/`. **Gap: figures not re-checked** |
| Mixed total 67k IOPS (47k + 20k) | Sum of the table values |
| NFS and ODF reference table | Source page text, from "previous tests on a different cluster". The original run is not identified. **Gap** |
| Planned test sequence | Source page "Proposed Performance Test Plan". Not run except the pod-level test; the reordering into one table follows the page's "Recommended execution order" |
| 10 GB/s sequential read fits network saturation; 22k IOPS per OSD saturation | Source page reasoning. Not isolated by a test |

Wording changes: date, kubeconfig path and the "Test 1" numbering removed. "Action required" and "Decision" wording became plain statements. The empty checkbox pre-requisite list became a sentence.

Page-standard pass (6 Dec 2026): PG line corrected to about 233 PG replicas per OSD. The pool table sums to 1,865 PGs (1024+16+512+256+1+7x8), all size 3, over 24 OSDs, so 1,865 x 3 / 24 = 233. The earlier 78 per OSD counted PGs, not replicas. The pointer to this evidence file was removed from the page.
