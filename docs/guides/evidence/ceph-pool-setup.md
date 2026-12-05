# Evidence: ceph-pool-setup.md

| Statement | Source |
|---|---|
| Diagram: items 1 and 2 are Step 2 (CephBlockPool `my-custom-pool`) and Step 3 (StorageClass). The ODF cluster and the workload are grey because the page does not create them. | diagrams/ceph-pool-setup.json |
| Pool and StorageClass settings (`targetSizeRatio`, `deviceClass`, `enableCrushUpdates`, `imageFeatures`, `mapOptions`) | `01-setup-storage-pools.sh` and the OOB pool spec quoted on the page |
| Ceph pool, placement group and `min_size` behaviour | Ceph documentation on pools and placement groups (URLs on the page) |
| "~6x slower" with one PG; "1 PG instead of 256" | Quoted from the page's earlier text. A search of `../../examples/` for "1 PG" and "256" found no matching sentence, so the source of this figure was not located |
| Terms | Standard Ceph, Rook and Kubernetes meanings; see ../../glossary.md |

Changes in the rewrite pass: wording only. "should" statements became facts, positional words were replaced with names, the long sections were split into H2 sections, and "Where these come from" was added. No command or result changed.

Gaps: the command outputs in the code blocks are the page's earlier examples; they were not re-run for this pass.
