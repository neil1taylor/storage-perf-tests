# Evidence: prerequisites.md

| Statement | Source |
|---|---|
| Diagram: items 1 to 4 match Steps 1 to 4 | diagrams/prerequisites.json |
| ROKS, ODF and OpenShift Virtualization requirements | URLs under "Where these come from" |
| The `performance` resource profile is the one the suite's tuning measurements use | `../odf-performance-best-practices.md` and its evidence file |
| Single-zone clusters are what the suite is run on | `szocp-cluster-baseline` and `odf-cluster-comparison` pages (`../../evidence/`) |

Changes: "recommended" wording became facts about what the suite uses; "Should show" comments became "Shows"; numbered sections became Step 1 to Step 6.

Gaps: the install commands for the CLI tools (Homebrew lines) were not run in this pass.
