# Evidence: install-ibm-vpc-file-csi.md

| Statement | Source |
|---|---|
| Driver name `vpc.file.csi.ibm.io`, deploy scripts, `scripts/apply-required-setup.sh`, `deploy/openshift/scc.yaml` | https://github.com/IBM/ibm-vpc-file-csi-driver |
| `providerID` format `ibm://<account-id>///<infra-name>/<instance-id>` with 7 segments; wrong format needs a node delete and recreate | Page text from a self-managed install on a lab cluster (see `../szocp-cluster-baseline.md` for the cluster); not in the vendor documentation |
| Missing leases and snapshotter RBAC must be added after deploy | Same lab install; not in the vendor documentation |
| Three StorageClasses used for performance testing; skipped variants | Page text; matches the File CSI settings in `../../00-config.sh` |
| dp2 profile limit of about 25 IOPS per GB | Page text and the PVC size comment in `../../00-config.sh`; IBM documentation not re-checked |
| Diagram: items 1 to 6 match Steps 3 to 7; the file share is grey | docs/diagrams/install-ibm-vpc-file-csi.json |

Changes in the rewrite pass: title shortened, short description, outcomes list, diagram, terms and placeholders added; lab account ID, cluster name and instance ID examples replaced by placeholders; Step 2 renamed because no build is needed; "Next steps" and "Where these come from" added.

Gaps: no command was re-run in this pass. The image tag `v2.0.28` and the sidecar versions are from the install that the page records and may be out of date. The `-eit` StorageClass statement ("not supported on RHCOS") is page text, not tested here.
- The Driver files section was added so that the relative paths in Steps 3 to 7 start from a cloned copy of the IBM driver repository. The repository URL is the one the page already cited.
