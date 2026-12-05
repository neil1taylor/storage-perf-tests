# Evidence: odf-replication-scale-comparison.md

Paths are in the storage-perf-tests main checkout.

| Statement | Source |
|---|---|
| Ranking tables (random, sequential) | `reports/results-perf-20260526-214036.csv`, `reports/summary-perf-20260526-214036.csv` (ranking run on 26 May 2026). Spot-checked: `rep2` rand-read 61,490 IOPS at 3.39 ms p99, `rep2` rand-write 43,326 IOPS, `rep3-virt` seq-read 6,336 IOPS, `ec-2-1` rand-write p99 89.65 ms. File CSI and `rep3`/`cephfs-rep3` rows not individually re-checked |
| `rep1` ramp (32, 64, 80 VMs) | `results/scale-test/rep1/ramp.csv`: 32 VMs 31,936 IOPS 1.65 ms; 64 VMs 63,872 IOPS 2.54 ms; 80 VMs 32.37 ms fail. Matches |
| File CSI 3000 ramp (1 to 96 VMs) | `results/scale-test/ibmc-vpc-file-3000-iops/ramp.csv`: 96 VMs 47,904 IOPS 0.63 ms, p50 0.35, p95 0.47. Matches for the rows checked |
| `rep3-virt` and `rep2` ramps (balanced), `rep3-virt` performance ramp, 100 IOPS ramp | Reports `reports/scale-test-rep3-virt-500iops-perf-20260524-*.html`, `...20260526-144456.html`, `scale-test-rep2-500iops-perf-20260525-*.html`, `scale-test-rep3-virt-100iops-perf-20260527-112354.html` (not opened to confirm which file holds which table). `results/scale-test/rep3-virt/ramp.csv` and `results/scale-test/rep2/ramp.csv` now hold later runs (rep3-virt uncapped tuned run; `rep2` ceiling 20 VMs at 500 IOPS). **Gap: page tables for rep3-virt (all variants) and rep2 (40-VM ceiling) not re-checked against raw ramp files** |
| Later `rep2` run at 20 VMs not comparable | `results/scale-test/rep2/ramp.csv` (20 VMs pass, 24 VMs 175.11 ms fail) against the page's 40-VM ceiling. The resource profile of the later run is not recorded. The page states this. **Contradiction between the two pages' ROKS ceilings is stated, not resolved** |
| Method fix (prefill, sync barrier, `filename=fio-testfile`) | `cloud-init/fio-runner.yaml`, `fio-profiles/*.fio`, commit 5420335 as named in the source page (removed from the reader page) |
| Pools missing from ranking (`rep3-enc`, `cephfs-rep2`, `rep1`) | Source page text |
| Per-VM overhead explanation; replica synchronous ack explanation; File CSI architecture explanation | Source page reasoning, not isolated by a test. File CSI replication behaviour is not cited to an IBM page. Gap |
| 96-VM File CSI stop due to NFS share quota | Source page text. Gap |
| Durability table | Ceph replica semantics, stated in the source page; not tested. Ceph URLs on the page not fetched |
| PG autoscaler `targetSizeRatio: 0.1`; about 6 times worse without | `CLAUDE.md` section "PG autoscaler and `targetSizeRatio`" |
| Reproduction and profile-switch commands | Source page text. Not re-run in this pass. Gap |
| 25 percent and 34 percent latency improvements in "each replica is a synchronous ack" | Source page; the source's two bullets quote p99 values for `rep2` and `rep1` at 32 VMs that appear in opposite order (1.65 to 2.51 ms for both). The page keeps the percentage claims only. Gap: not verified |

Wording changes: dated header, "TL;DR", "Recommended defaults", "safe production default", "sweet spot" and "Don't plan" advice removed or turned into facts. "Caveat learned the hard way" became a plain statement.
