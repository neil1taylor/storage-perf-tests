# Evidence: Learn how OpenShift on IBM Cloud ROKS runs the tests

## namespaces
- **Statement:** Test namespace `vm-perf-test`; ODF in `openshift-storage`.
- **Source:** `TEST_NAMESPACE` and `ODF_NAMESPACE` in `00-config.sh` lines 90-91.

## bx3d
- **Statement:** The suite stores the flavor in `BM_FLAVOR`.
- **Source:** `grep BM_FLAVOR 00-config.sh`.

## roks
- **Statement:** IBM runs the control plane; you run the workers.
- **Source:** IBM Cloud Red Hat OpenShift documentation.

## Gaps
- The table of reasons for bare metal (nested virtualization, noisy neighbours, NVMe speed) was kept from the earlier text and has no cited URL; no IBM page was found to cite for the nested-virtualization statement.
- The bx3d hardware description (Xeon, memory, NVMe count) was not re-checked against the IBM Cloud flavor list.
