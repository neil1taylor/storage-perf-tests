# Evidence: Look up terms in the ROKS VM storage test suite

## definitions
- **Statement:** The definitions of Kubernetes, Ceph, fio and IBM Cloud terms.
- **Source:** Kept from the earlier glossary text; general definitions match the Kubernetes, Ceph, KubeVirt and fio documentation.

## tuning-figures
- **Statement:** Percentage and vCPU figures in the six ODF tuning terms (balanced, big-osd, cephConfig, iothreads, mclock, osd_memory_target, performance profile, resourceProfile).
- **Source:** Attributed on the page to the ODF Performance Best Practices guide, whose results come from the test runs recorded in the repository's reports. They were not re-derived for this rewrite.

## pool-names
- **Statement:** `rep3-enc` and `rep3-virt` StorageClass names and `ODF_POOLS` entries.
- **Source:** `00-config.sh` lines 133-145 and `ODF_DEFAULT_SC`.

## flag
- **Statement:** `--extra-sc` and `EXTRA_STORAGE_CLASSES`.
- **Source:** `04-run-tests.sh`, `00-config.sh`.

## grouping
- **Statement:** Entries were regrouped into six sections and sorted within each; no entry was dropped.
- **Source:** 74 entries before and after.

## Gaps
- The entry text for `dp2` throughput and IOPS limits, `EIT` and `ENI/VNI` is IBM Cloud File Storage behaviour kept from the earlier text; no IBM URL was re-checked.
- `nconnect` was reworded to say the suite has not tested it; the earlier text said it could help.
- Removed from entries: advice wording ("recommended", "use only when", "do not stack"), "this project measured", the commit hash for the iothreads default.
