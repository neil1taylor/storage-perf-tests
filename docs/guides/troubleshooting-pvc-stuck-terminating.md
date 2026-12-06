# Why do test PVCs stay in the Terminating state?

PVCs stay in Terminating after clean-up when a pod or VM still uses them or when a Ceph RBD volume holds a lock. Find the user, or wait for the lock.

![A test run in seven stages from startup to report generation. The stage PVCs is in bold, because this failure shows up there.](images/troubleshooting-pvc-stuck-terminating.drawio.svg)

[Download the editable diagram](images/troubleshooting-pvc-stuck-terminating.drawio.svg) to open it in draw.io. The bold label is the stage of a test run where this failure shows up, and the other stages are grey.

3. PVCs.

## Terms used in this page

- **Finalizer**: a marker on a Kubernetes object that blocks its deletion until a controller removes it.
- **RBD**: RADOS block device, the Ceph block storage that backs ODF volumes.

## What's happening

PVCs stay in the `Terminating` state after clean-up.

## Why it's happening

- **A finalizer blocks the deletion.** A pod or VM still uses the PVC.
- **A Ceph RBD volume is locked.** The RBD image has a lock that prevents deletion. The lock usually clears after a few minutes.

## How to fix it

1. Look at the PVCs and the pods that use them:

   ```bash
   oc get pvc -n vm-perf-test
   oc describe pvc <name> -n vm-perf-test
   oc get pods -n vm-perf-test | grep <vm-name>
   ```

2. If the VM is gone and a pod still holds the PVC, delete the pod:

   ```bash
   oc delete pod <pod-name> -n vm-perf-test --force --grace-period=0
   ```

3. For a locked RBD volume, wait a few minutes. Check Ceph for stuck operations.

## Next steps

- [All troubleshooting pages](troubleshooting.md)
- [Running Tests](running-tests.md): the normal test run
- [Configuration Reference](configuration-reference.md): the settings named on this page

## Where these come from

The symptoms are the messages that the suite scripts log; see `04-run-tests.sh`, `01-setup-storage-pools.sh` and `lib/` in the test suite files (see [Prepare a ROKS cluster and tools](../guides/prerequisites.md)). The Ceph, ODF and KubeVirt commands are the standard diagnostics: [Red Hat OpenShift Data Foundation documentation](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation), [KubeVirt user guide](https://kubevirt.io/user-guide/) and [Ceph pools](https://docs.ceph.com/en/latest/rados/operations/pools/).
