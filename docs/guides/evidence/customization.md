# Evidence: customization.md

| Statement | Source |
|---|---|
| `ODF_POOLS` entry format `name:type:params` for replicated, erasurecoded and cephfs | `00-config.sh` line 133 onward and `01-setup-storage-pools.sh` |
| `VM_SIZES` format `label:vCPU:memory` | `00-config.sh` line 104 onward |
| `FILE_CSI_DISCOVERY` values `auto` and `manual`; `FILE_CSI_PROFILES` array | `00-config.sh` line 172 onward |
| EC pools need k+m hosts with `failureDomain: host` | Ceph pool documentation (URL on the page); `../../concepts/erasure-coding-explained.md` |
| Diagram: item 1 is `00-config.sh`, item 2 is a new file in `fio-profiles/`; `01-setup-storage-pools.sh` and `04-run-tests.sh` are grey | diagrams/customization.json |

Gaps: the example custom profiles (`my-workload.fio`, `my-database.fio`) were not run in this pass. The note that some ODF versions allow one CephFilesystem per cluster has no recorded test in this repository.
