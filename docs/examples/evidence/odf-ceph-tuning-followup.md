# Evidence: odf-ceph-tuning-followup-2026-06-06.md

| Statement | Source |
|---|---|
| Four-cell matrix, deltas, interaction terms | Source page text. The numbers were extracted from `qd-summary.json` and `qd.csv` of the sweeps `tune-20260606-075823` (Sweep A: cells A and B, baseline VM template) and `tune-20260606-082906` (Sweep B: cells C and D, IOThreads template), run on 6 June 2026. The result directories `results/tune-20260606-*` and the per-sweep HTML reports do not exist in the checkout (confirmed by listing `results/`). **Gap: figures cannot be re-checked against raw data** |
| Earlier `big-osd` baseline 343,107 IOPS, write p99 52.691, read p99 30.015 | `results/tune-20260604-135830/` and `reports/tune-sweep-rep3-virt-tune-20260604-135830.html` |
| Cluster, hardware, workload | Source page header (cluster `ocp-virt-420-v2-cluster`, eu-de; name omitted on the page) |
| `osd_memory_target` at 4 GiB (`4294967296`) | Phase 0 check in the source page. Gap: command output not kept |
| 20 GB memory target in `big-osd+mclock` | `TUNE_CONFIGS[big-osd+mclock]` in `00-config.sh` |
| Cell A within +3.5 percent of the earlier baseline | Source page text. 355,169 against 343,107 gives +3.5 percent (arithmetic checked) |
| Mechanism explanations (IOThreads, throttle back-pressure, interaction) | Source page reasoning. Not isolated by any test. The page marks the combined-stack mechanism as consistent with the data, not proven |
| IOThreads change in the VM template | Source page statement ("merged into the integration branch"). `vm-templates/vm-template.yaml` not re-opened here. Gap |
| Sweep duration 35 to 45 minutes, reproduction command | Source page text. Command not re-run in this pass. Gap |
| Significance thresholds of 20 and 30 percent | Source page ("candidate evaluation"). The thresholds come from the candidates planning page, which does not state them. Gap |

Wording changes: dated headers, run IDs, sweep names and "TL;DR" removed from the page. Forward-looking ideas became "Next steps". "Not recommended" became a plain statement that the combined stack is a regression.
