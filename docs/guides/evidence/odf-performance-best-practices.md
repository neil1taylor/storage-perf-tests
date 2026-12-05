# Evidence: odf-performance-best-practices.md

Measured figures on the page come from the lab runs in the example write-ups. The run dates and run IDs that were in the page text are kept here.

| Statement area | Source |
|---|---|
| balanced baseline, big-osd discovery, resource profile effect | ../../examples/odf-osd-resource-tuning-2026-06-04.md (measured 2026-06-04, rerun 2026-06-07) |
| iothreads and mclock factorial, memtarget cells A to D | ../../examples/odf-ceph-tuning-followup-2026-06-06.md (2026-06-06; memtarget isolation updated 2026-06-09) |
| candidate list and the do-not-apply set | ../../examples/odf-ceph-tuning-candidates-2026-06-04.md |
| density curves | paired runs 2026-06-08 and 2026-06-09; plain performance run scale-tuned-20260608-172541, performance plus 20 G memtarget run scale-tuned-20260609-123256, uncapped big-osd ramp scale-tuned-20260608-102554 |
| QD ladder at big-osd | ladder run tune-20260608-061514 (267k IOPS at QD=32 in the ladder against about 341k for fresh VMs) |
| gap between performance and big-osd (+34% IOPS) | direct comparison closed 2026-06-08 |

Page last updated 2026-06-09 (line removed from the page).

Run records named on the page without their IDs (moved here in the rewrite pass):

| Page statement | Run directory |
|---|---|
| balanced plus iothreads (Step 4 table) | `results/tune-20260608-074347/` |
| performance plus iothreads (Step 4 table) | `results/tune-20260608-080358/` |
| density-ceiling ramp for rep3-virt | `results/scale-test/rep3-virt/ramp.csv` |

Rewrite pass: "we measured" and "we observed" became passive statements; "Honest note" became "Gap"; the headings "Scope and honest caveats", "Where most operators should land", "Rungs we do NOT have evidence for", "Why each recommendation" and "What we do NOT have enough evidence to recommend" were renamed; Step and "Why setting" sections were promoted to H2 so that no section passes 800 words. Link text with file dates was replaced by descriptive text; the file names are unchanged.

Gaps: the "Four fresh-VM single-QD samples ... landed at 343,107 / 340,972 / 341,920" sentence lists three figures for four samples. The page keeps the sentence unchanged and the source write-up does not list the fourth. The statement that disabling C-states by MachineConfig does not work on managed ROKS is quoted from the candidate write-up and was not re-tested.
