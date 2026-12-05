# Evidence: Understand how Ceph and ODF store data on ROKS

## pools-table
- **Statement:** The pool table (rep3, rep2, cephfs-rep3, cephfs-rep2, ec-2-1, ec-3-1, ec-2-2, ec-4-2) names, replica counts and k and m values.
- **Source:** `ODF_POOLS` in `00-config.sh` lines 133-145. `rep1` exists in the list and is described in `README.md` line 84.

## architecture
- **Statement:** RADOS, MON, OSD, MGR, MDS roles; placement groups; RBD and CephFS.
- **Source:** Ceph documentation pages listed under Where these come from.

## default-odf
- **Statement:** Default ODF StorageClass names `ocs-storagecluster-ceph-rbd`, `ocs-storagecluster-ceph-rbd-virtualization`, `ocs-storagecluster-cephfs`.
- **Source:** `ODF_DEFAULT_SC` and `ODF_DEFAULT_CEPHFS_SC` in `00-config.sh` lines 148-152. The virtualization class name is from Red Hat ODF behaviour and kept from the earlier text.

## vsan
- **Statement:** The vSAN OSA and ESA findings and the HCIBench comparison.
- **Source:** Each bullet cites its own URL in the page; the URLs are repeated under Where these come from. They were not re-fetched.

## Gaps
- Resource profile descriptions (Lean, Balanced, Performance) were kept from the earlier text; the Red Hat ODF page for resource profiles was not re-read.
- The statement that rep2 blocks I/O with one OSD down depends on `requireSafeReplicaSize: true`; it is Ceph behaviour and was not re-tested.
