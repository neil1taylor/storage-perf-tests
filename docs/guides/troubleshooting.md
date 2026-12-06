# Where do I look when a storage test run fails?

Each failure of a storage test run has its own page with the symptom, the cause and the fix. Find the stage of the run where the failure shows up.

![The seven stages of a test run from startup through storage pools, PVCs, VM boot, SSH, fio and report generation. Each stage lists the troubleshooting pages for it below.](images/troubleshooting.drawio.svg)

[Download the editable diagram](images/troubleshooting.drawio.svg) to open it in draw.io. Bold labels are the stages that have troubleshooting pages.

1. Startup: login and cluster context.
2. Storage pools: CephBlockPool and StorageClass.
3. PVCs: binding.
4. VM boot: the virt-launcher pod.
5. SSH to the VM.
6. fio service and timeouts.
7. Report generation.

## Terms used in this guide

- **ODF (OpenShift Data Foundation)**: Red Hat's storage layer for OpenShift. It runs Ceph on the cluster's workers and exposes the storage through StorageClasses.
- **Pool**: a Ceph logical group of data with one protection policy, either replication or erasure coding.
- **PVC (PersistentVolumeClaim)**: a request for a volume. Kubernetes creates the volume from the StorageClass the claim names.
- **fio (Flexible I/O Tester)**: the open-source tool that generates the test I/O and reports IOPS, bandwidth and latency.
- **KubeVirt**: the open-source project behind OpenShift Virtualization. It runs virtual machines as pods.

## Startup

- [Why does the suite stop with an oc not authenticated error?](troubleshooting-cluster-connectivity-check-failed.md)
- [How do I resume an interrupted storage test run?](troubleshooting-resume-an-interrupted-run.md)
- [How do I collect logs and health data for a failed test run?](troubleshooting-collect-logs-and-health-for-a-failed-run.md)

## Storage pools

- [Why does a CephBlockPool never become ready in a test run?](troubleshooting-cephblockpool-not-ready.md)
- [Why does the test run say a StorageClass was not found?](troubleshooting-storageclass-not-found.md)
- [Why does a CephFilesystem not become ready in a test run?](troubleshooting-cephfilesystem-not-ready.md)
- [Why does Pool CSI setup fail or create no bench-pool class?](troubleshooting-pool-csi-filesharepool-setup-fails.md)

## PVCs

- [Why does a test PVC never reach the Bound state?](troubleshooting-pvc-stuck-in-pending.md)
- [Why do test PVCs stay in the Terminating state?](troubleshooting-pvc-stuck-terminating.md)

## VM boot

- [Why does a test VM stay in Scheduling or Pending?](troubleshooting-vm-stuck-in-scheduling.md)
- [Why does a test VM run but its fio service never finish?](troubleshooting-vm-runs-but-fio-does-not.md)

## SSH

- [Why can't I open an SSH session to a test VM with virtctl?](troubleshooting-cannot-ssh-into-a-test-vm.md)
- [Why does SSH to a test VM time out during a test run?](troubleshooting-ssh-times-out-during-a-test-run.md)
- [Why does the test suite report a missing SSH key?](troubleshooting-ssh-key-not-found.md)

## fio

- [Why does fio exit with code 15 or time out in a test VM?](troubleshooting-fio-exceeds-the-timeout.md)
- [Why does fio exit with a non-zero code in a test VM?](troubleshooting-fio-exits-with-an-error.md)

## Reports

- [Why does 05-collect-results.sh produce an empty CSV?](troubleshooting-results-csv-is-empty.md)
- [Why does the HTML report show no data in its charts?](troubleshooting-html-report-shows-no-data.md)
- [Why does the report script skip the XLSX report?](troubleshooting-xlsx-report-is-skipped.md)

## Next steps

- [Running Tests](running-tests.md): the normal test run
- [Configuration Reference](configuration-reference.md): the timeouts and parameters
- [Project Architecture](../architecture/project-architecture.md): the script pipeline

## Where these come from

- Red Hat OpenShift Data Foundation documentation: [https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation)
- KubeVirt user guide: [https://kubevirt.io/user-guide/](https://kubevirt.io/user-guide/)
- Ceph pools: [https://docs.ceph.com/en/latest/rados/operations/pools/](https://docs.ceph.com/en/latest/rados/operations/pools/)
- The failures listed are the ones the suite scripts log; see `04-run-tests.sh` and `lib/` in the test suite files (see [Prepare a ROKS cluster and tools](../guides/prerequisites.md)).
