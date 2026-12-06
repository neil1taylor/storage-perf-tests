# Why does a test VM stay in Scheduling or Pending?

A test VM that never reaches Running has too few cluster resources, an unbound PVC, a slow image clone or a failed VM object. Check each in turn.

![A test run in seven stages from startup to report generation. The stage VM boot is in bold, because this failure shows up there.](images/troubleshooting-vm-stuck-in-scheduling.drawio.svg)

[Download the editable diagram](images/troubleshooting-vm-stuck-in-scheduling.drawio.svg) to open it in draw.io. The bold label is the stage of a test run where this failure shows up, and the other stages are grey.

4. VM boot.

## Terms used in this page

- **VMI**: VirtualMachineInstance, the running copy of a VM in KubeVirt.
- **DataVolume (DV)**: the CDI resource that creates a PVC and fills it with an image, here the VM's root disk.

## What's happening

The VM does not reach the `Running` state. The VMI shows `Scheduling` or `Pending`.

## Why it's happening

- **The cluster has too little CPU or memory.**
- **The data disk PVC is stuck in Pending.**
- **The root disk image is still cloning.** The suite monitors DataVolume clone progress and logs each change. If the progress is unchanged for `DV_STALL_THRESHOLD` consecutive polls, it logs a warning. With `DV_STALL_ACTION=fail` it aborts at once.
- **The VM object reports a failure,** for example a bad DataSource reference. `wait_for_vm_running` detects this on the first poll and fails with the error message.

## How to fix it

1. Look at the VMI and the recent events:

   ```bash
   oc get vmi -n vm-perf-test
   oc describe vmi <vm-name> -n vm-perf-test
   oc get events -n vm-perf-test --sort-by='.lastTimestamp' | tail -20
   ```

2. Check the resources that nodes have free:

   ```bash
   oc describe nodes | grep -A5 "Allocated resources"
   ```

3. Check the data disk PVC:

   ```bash
   oc get pvc -n vm-perf-test
   oc describe pvc <vm-name>-data -n vm-perf-test
   ```

4. Check the clone of the root disk. The log shows lines such as `[INFO] VM perf-rep3-small-50gi-c1-1: DV clone in progress (15.0%)` and then `DV clone complete, waiting for VM boot...`. To check by hand:

   ```bash
   oc get dv -n vm-perf-test
   ```

5. Check the VM's failure conditions:

   ```bash
   oc get vm <vm-name> -n vm-perf-test -o jsonpath='{.status.conditions}'
   ```

## Next steps

- [All troubleshooting pages](troubleshooting.md)
- [Running Tests](running-tests.md): the normal test run
- [Configuration Reference](configuration-reference.md): the settings named on this page

## Where these come from

The symptoms are the messages that the suite scripts log; see `04-run-tests.sh`, `01-setup-storage-pools.sh` and `lib/` in the test suite files (see [Prepare a ROKS cluster and tools](../guides/prerequisites.md)). The Ceph, ODF and KubeVirt commands are the standard diagnostics: [Red Hat OpenShift Data Foundation documentation](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation), [KubeVirt user guide](https://kubevirt.io/user-guide/) and [Ceph pools](https://docs.ceph.com/en/latest/rados/operations/pools/).
