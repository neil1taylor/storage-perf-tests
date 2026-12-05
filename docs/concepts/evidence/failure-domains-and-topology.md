# Evidence: Understand failure domains and topology in Ceph on ROKS

## tree
- **Statement:** The example `ceph osd tree` output for 3 nodes with 8 NVMe drives each (24 OSDs, weight 69.96758).
- **Source:** Example output kept from the earlier text. The weights are consistent: 24 x 2.91532 = 69.968. It is shown as an example of the layout, not a recorded run.

## failure-domain-host
- **Statement:** All pools use `failureDomain: host`.
- **Source:** `01-setup-storage-pools.sh` and the pool definitions generated from `ODF_POOLS`; see the section "How This Project Uses Failure Domains".

## mechanics
- **Statement:** CRUSH rules, device classes, minimum failure domains per pool type.
- **Source:** Ceph CRUSH and pools documentation.

## rack-assignment
- **Statement:** ROKS assigns rack labels to workers round-robin.
- **Source:** Kept from the earlier text. The page states it is ROKS-specific and not in upstream docs; no IBM URL is cited.

## Gaps
- The round-robin rack assignment and the Multi-AZ behaviour are ROKS-specific statements kept from the earlier text, with no IBM documentation URL to cite.
- The diagnostics command blocks were not re-run for this rewrite.
