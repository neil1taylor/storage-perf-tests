# Evidence: troubleshooting.md

| Statement | Source |
|---|---|
| Each symptom and message quoted (for example `StorageClass <name> not found - skipping pool`) | Log messages in `01-setup-storage-pools.sh`, `04-run-tests.sh` and `lib/*.sh` |
| Diagram: items 1 to 7 are the seven stages that have a section on the page | diagrams/troubleshooting.json |
| Ceph, KubeVirt and ODF diagnostics | Commands on the page; vendor URLs under "Where these come from" |

Not met: `check.py --type troubleshooting` reports that the title is a question (fixed: the title is now a question) but also that the page lacks the three sections "What's happening", "Why it's happening" and "How to fix it". The page is an index of many failures with Symptom, Check, Cause and Fix per entry, not one troubleshooting topic. Splitting it into one page per failure is the way to meet the type; that was not done.

Gaps: the fixes were not re-run in this pass.

Update: the page is now an index. Each failure has its own page, `troubleshooting-<name>.md`, with its own evidence file. The fixes were still not re-run.
