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
