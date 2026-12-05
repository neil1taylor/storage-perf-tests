# Evidence: vsi-storage-testing-guide.md

| Statement | Source |
|---|---|
| Bandwidth profiles, IOPS tiers, volume limits | IBM Cloud documentation URLs under "Where these come from" (profiles, bandwidth allocation, block storage profiles, capacity and performance) |
| ODF add-on parameters (`osdStorageClassName`, `osdSize`, `numOfOsd`, `resourceProfile`) | IBM page "Deploying ODF on VPC clusters" (URL on the page) |
| ODF resource table | Red Hat ODF planning guide, infrastructure requirements (URL on the page) |
| `BLOCK_CSI_DEDUP` default | `00-config.sh` lines 256-261: `true` on single-zone clusters, `false` on multi-zone. Corrected in this pass. |
| File CSI uses NFSv4.1 and `hard,nfsvers=4.1,sec=sys`; EIT unsupported on RHCOS; 300 shares per account | Page text from earlier lab work and IBM documentation; not re-checked |
| Diagram: items 1 to 3 are the three backends; the test VM is grey | diagrams/vsi-storage-testing-guide.json |

Gaps: the prices in the "Practical example" (about $0.10 per GiB per month) and the figures 48,000 IOPS single-client cap and 8,192 Mbps cap were not re-checked against current IBM documentation. Headings with "recommend" were renamed to "Settings" and "Configurations by Cluster Size".
