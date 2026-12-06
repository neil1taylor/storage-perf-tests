# Evidence: roks-vs-vcf-comparison.md

Paths are in the storage-perf-tests main checkout unless stated.

| Statement | Source |
|---|---|
| ROKS random, sequential and mixed figures (IOPS, bandwidth, p99) | `reports/results-perf-20260526-214036.csv` and `reports/summary-perf-20260526-214036.csv` (ranking run on 26 May 2026; ODF 4.20.7, resourceProfile balanced, 3 workers bx2d.metal.96x384, after the prefill fix). Spot-checked: rep2 rand-read 61,490 IOPS, rep2 rand-write 43,326, rep3-virt mixed 34,314 read and 14,740 write, ec-2-1 rand-write p99 89.65 ms |
| VCF figures (all VCF columns) | Source page text only: "VCF 150 GiB results from ranking run 20260225 (medium VM, 150Gi)", from the sister VMware project. The raw VCF files are not in this repository. **Gap: not re-checked against raw data** |
| VCF scale-test row (21 VMs, 20,958 IOPS, 4.29 ms, breach at 26 VMs 36.96 ms) | `docs/examples/vsan-reference/raid5-ftt1/ramp-summary.json` |
| ROKS scale-test rows (rep3-virt 16 VMs, rep2 20 VMs, breach values) | Source page text; the matching run is in `reports/scale-test-rep2-500iops-perf-20260528-120456.html` and `reports/scale-test-rep3-virt-500iops-perf-20260528-105803.html` (not opened to confirm). `results/scale-test/rep2/ramp.csv` shows rep2 passing at 20 VMs and failing at 24 VMs (p99 175.11 ms), which matches. **Gap: rep3-virt row not re-checked** |
| ROKS ceilings differ from 32 and 40 VMs in the replication page | Both runs recorded in the two pages; whether the resource profile matched is not recorded. Stated on the page as not directly comparable |
| Fio settings in the test-conditions table | Source page text; fio profiles in `fio-profiles/*.fio` |
| `volumeMode: Block` gives `host_device` and `aio=native`; 48 times write penalty with Filesystem | Source page text and `reports/odf-write-latency-investigation.md` |
| Earlier ROKS write p99 of 50 to 354 ms was caused by sparse RBD allocation and zero-region reads; 5 to 33 ms after the prefill | Source page text; `cloud-init/fio-runner.yaml` (prefill block) |
| `cephfs-rep2` PVCs do not bind (CephFS CSI auth caps) | Source page text; `CLAUDE.md` section "CephFS CSI auth caps" |
| Pool CSI driver not installed on the measured cluster | Source page text |
| Mapping of ROKS to VCF storage types | Source page text; labelled as approximate on the page |
| Reason for the VCF NFS Endurance advantage (IOPS scale per GB) | Source page text. IBM File profile caps: URL on the page, not fetched |

Wording changes: the dated "Methodology update" banner became a plain statement; interpretation sentences keep the original conclusions.

Resolution of the ceiling contradiction (32 and 40 VMs against 16 and 20 VMs): read from `results/scale-test/*/ramp-summary.json`, `results/scale-test/rep2/step-*/diagnostics/ceph-status.txt` and the HTML reports in `reports/`. Findings:

- Earlier runs: `perf-20260524-135819` (`rep3-virt`, 32 VMs) and `perf-20260525-175707` (`rep2`, 48 VMs at a 15 ms SLA, 40 VMs at 5 ms). The `balanced` profile is as the page states; the raw run files do not record the profile.
- Later runs: `perf-20260528-105803` (`rep3-virt`, 16 VMs) and `perf-20260528-120456` (`rep2`, 20 VMs, p99 175.11 ms at 24 VMs). Same cluster description in `ramp-summary.json` (3 workers `bx2d.metal.96x384`, 24 OSDs). `ceph-status.txt` of the `rep2` run shows `24 osds: 24 up (since 44h)`, so the OSDs restarted about 26 May 16:00, after the `performance` profile run `perf-20260526-144456` (`rep3-virt`, 48 VMs). The earlier `rep1` run on 26 May shows OSDs up since 7 days.
- The ODF `resourceProfile` is logged only from the 4 June 2026 runs onward (`balanced`). No run file from 24 to 28 May records it.
- Conclusion: the data does not say why the 28 May ceilings are lower. The pages state both sets with their conditions and say they are not comparable.

Page-standard pass (6 Dec 2026): ceiling contradiction checked again against results/scale-test/*/ramp-summary.json. rep2 20 VMs is run perf-20260528-120456 (28 May); rep1 64 VMs is perf-20260526-055321 (26 May); the VMware run is odf-parity-20260528-101735 (28 May), so the VMware comparison uses the 28 May ROKS runs. The pages state both sets and that they are not comparable; the data does not say why the 28 May ceilings are lower. Downloads named on the pages: scale-test-roks-vs-vcf-raid5-ftt1.html, ranking-report-example.html, ranking-perf-20260228-164717.html and compare-perf-20260228-164717-vs-perf-20260227-203655.html (the last two are in the main checkout reports/ folder, not in git).
