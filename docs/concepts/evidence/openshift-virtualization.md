# Evidence: Understand OpenShift Virtualization as the test harness

## vm-sizes
- **Statement:** small 2 vCPU 4Gi, medium 4 vCPU 8Gi, large 8 vCPU 16Gi.
- **Source:** `VM_SIZES` in `00-config.sh` lines 104-108.

## disks
- **Statement:** Root disk is a DataVolume cloned from a DataSource; data disk is the disk under test; cloud-init disk.
- **Source:** `vm-templates/vm-template.yaml`, `cloud-init/fio-runner.yaml`.

## raw
- **Statement:** CDI converts qcow2 to raw.
- **Source:** KubeVirt CDI README (cited in the page).

## snapshot
- **Statement:** Snapshot and quiesce behaviour per storage backend.
- **Source:** KubeVirt snapshot documentation; table kept from the earlier text.

## Gaps
- The snapshot compatibility table by storage backend was kept from the earlier text and not re-tested.
- The measured performance impacts of file-on-filesystem indirection are in the Latency Patterns guide, not on this page.
