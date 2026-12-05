# Evidence: encrypted-storage-setup.md

| Statement | Source |
|---|---|
| Diagram: items 1 to 4 match the three Key Protect resources and the Encrypted StorageClasses section | diagrams/encrypted-storage-setup.json |
| Key Protect, ODF encryption, ceph-csi encryption, LUKS2 | The four URLs under "Where these come from" |
| CDI copy-clone from an unencrypted source into an encrypted PVC fails, so the root disk uses a non-encrypted StorageClass | Page text; the test records are in `../../examples/` |

Changes in the rewrite pass: the CDI statement was reworded earlier from "you might expect" to a plain statement; this pass promoted sub-headings of the cloning section to H2 sections, replaced positional words with section names, added "Next steps", and renamed "References" to "Where these come from".

Gaps: the timings quoted in comments ("about 20 to 30 s", "about 40 s") are from earlier lab runs and are not re-run.
