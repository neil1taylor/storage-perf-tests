# Evidence: configuration-reference.md

| Statement | Source |
|---|---|
| Every parameter, default and array | `00-config.sh` (read in full for the variables named in the page) |
| Variables with `${VAR:-default}` can be overridden by environment variables; arrays can only be edited in the file | `00-config.sh` (the pattern is used for scalar settings; arrays are declared with `declare -a`) |
| `00-config.sh` checks the cluster on load and stops with `[FATAL]` when `oc` is not logged in | `00-config.sh` lines 17 onward (`OC_SKIP_CLUSTER_CHECK`) |
| `BLOCK_CSI_DEDUP` default is `true` on single-zone and `false` on multi-zone clusters | `00-config.sh` lines 256-261. The earlier page said only `true`; corrected in this pass. |
| Diagram: item 1 is the environment-variable override, item 2 is `00-config.sh`; the scripts and `results/` and `reports/` are grey | diagrams/configuration-reference.json; scripts listed by `grep -l 00-config.sh *.sh` |

Gaps: the IBM Cloud File profile and IOPS limits quoted in the PVC size comment were not re-checked against current IBM documentation.
