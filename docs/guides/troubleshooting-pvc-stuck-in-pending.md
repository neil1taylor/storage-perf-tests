# Why does a test PVC never reach the Bound state?

A PVC stays Pending when its StorageClass is missing, the KMS token secret is absent, Ceph is full or the provisioner pod is down. Check each cause.

![A test run in seven stages from startup to report generation. The stage PVCs is in bold, because this failure shows up there.](images/troubleshooting-pvc-stuck-in-pending.drawio.svg)

[Download the editable diagram](images/troubleshooting-pvc-stuck-in-pending.drawio.svg) to open it in draw.io. The bold label is the stage of a test run where this failure shows up, and the other stages are grey.

3. PVCs.

## Terms used in this page

- **PVC**: PersistentVolumeClaim, a request for a volume.
- **KMS token secret**: the `ceph-csi-kms-token` secret that encrypted Ceph pools need to reach the key service.

## What's happening

The PVC never reaches the `Bound` state.

## Why it's happening

- **The StorageClass does not exist.**
- **The KMS token is missing (encrypted pools).** Encrypted PVCs need the `ceph-csi-kms-token` secret in the test namespace. `01-setup-storage-pools.sh` creates it when `rep3-enc` is in the pool list. It is missing if you skipped that step or the source secret `ibm-kp-secret` was missing.
- **The Ceph pools are full.**
- **The CSI provisioner pod is not running.**

## How to fix it

1. Read the PVC's events:

   ```bash
   oc describe pvc <name> -n vm-perf-test
   oc get sc
   ```

2. For an encrypted pool, check the KMS token secret. If it is missing, run `./01-setup-storage-pools.sh` again. [Encrypted Storage Setup](encrypted-storage-setup.md) describes how to create it by hand.

   ```bash
   oc get secret ceph-csi-kms-token -n vm-perf-test
   ```

3. Check the Ceph capacity:

   ```bash
   oc exec -n openshift-storage $(oc get pods -n openshift-storage -l app=rook-ceph-tools -o name) -- ceph df
   ```

4. Check the CSI driver pods:

   ```bash
   oc get pods -n openshift-storage | grep csi
   ```

## Next steps

- [All troubleshooting pages](troubleshooting.md)
- [Running Tests](running-tests.md): the normal test run
- [Configuration Reference](configuration-reference.md): the settings named on this page

## Where these come from

The symptoms are the messages that the suite scripts log; see `04-run-tests.sh`, `01-setup-storage-pools.sh` and `lib/` in the test suite files (see [Prepare a ROKS cluster and tools](../guides/prerequisites.md)). The Ceph, ODF and KubeVirt commands are the standard diagnostics: [Red Hat OpenShift Data Foundation documentation](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation), [KubeVirt user guide](https://kubevirt.io/user-guide/) and [Ceph pools](https://docs.ceph.com/en/latest/rados/operations/pools/).
