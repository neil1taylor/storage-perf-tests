# Evidence: Understand erasure coding and replication in Ceph pools

## ec-profiles
- **Statement:** k and m for ec-2-1, ec-3-1, ec-2-2, ec-4-2 and their host needs.
- **Source:** `ODF_POOLS` in `00-config.sh` lines 143-146 (`erasurecoded:2:1`, `3:1`, `2:2`, `4:2`). Efficiency is k/(k+m): 66.7%, 75.0%, 50.0%, 66.7%.

## ec-mechanics
- **Statement:** Chunk placement, read and write behaviour, failure-domain limits.
- **Source:** Ceph erasure-code and CRUSH documentation.

## changes
- **Statement:** ec-3-1 row added; "production-grade" claim and "Recommendation" label replaced with the stated arithmetic and facts.
- **Source:** Earlier text had an opinion with no source.

## Gaps
- The performance statements (EC writes slower, reads competitive) are explanations kept from the earlier text, not figures from a recorded run.
- "Normal reads only access k OSDs" is Ceph behaviour; not re-tested.
