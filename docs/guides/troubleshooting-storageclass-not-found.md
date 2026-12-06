# Why does the test run say a StorageClass was not found?

The test run skips a pool when its StorageClass is missing. Run the storage setup scripts and confirm that the provisioner pods are running.

![A test run in seven stages from startup to report generation. The stage Storage pools is in bold, because this failure shows up there.](images/troubleshooting-storageclass-not-found.drawio.svg)

[Download the editable diagram](images/troubleshooting-storageclass-not-found.drawio.svg) to open it in draw.io. The bold label is the stage of a test run where this failure shows up, and the other stages are grey.

2. Storage pools.

## Terms used in this page

- **StorageClass**: a type of storage available in the cluster. A PVC names the StorageClass that creates its volume.
- **File CSI**: the IBM Cloud File Storage for VPC CSI driver, which provides the `vpc-file` StorageClasses.

## What's happening

The test run logs `StorageClass <name> not found — skipping pool`, and the pool is left out of the run.

## Why it's happening

- The StorageClass was never created, because `01-setup-storage-pools.sh` (ODF StorageClasses) or `02-setup-file-storage.sh` (File CSI StorageClasses) has not run.
- The provisioner pods of the StorageClass are not running.

## How to fix it

1. List the StorageClasses that the suite creates:

   ```bash
   oc get sc | grep perf-test
   oc get sc | grep vpc-file
   ```

2. Run `./01-setup-storage-pools.sh` to create the ODF StorageClasses.
3. Run `./02-setup-file-storage.sh` to discover the File CSI StorageClasses.
4. Check that the provisioner pods of the StorageClass are running.

## Next steps

- [All troubleshooting pages](troubleshooting.md)
- [Running Tests](running-tests.md): the normal test run
- [Configuration Reference](configuration-reference.md): the settings named on this page

## Where these come from

The symptoms are the messages that the suite scripts log; see `04-run-tests.sh`, `01-setup-storage-pools.sh` and `lib/` in the test suite files (see [Prepare a ROKS cluster and tools](../guides/prerequisites.md)). The Ceph, ODF and KubeVirt commands are the standard diagnostics: [Red Hat OpenShift Data Foundation documentation](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation), [KubeVirt user guide](https://kubevirt.io/user-guide/) and [Ceph pools](https://docs.ceph.com/en/latest/rados/operations/pools/).
