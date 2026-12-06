# Why does Pool CSI setup fail or create no bench-pool class?

Pool CSI setup in 02-setup-file-storage.sh can fail or leave out the bench-pool StorageClass. Check the CRD, the resource group and the controller logs.

![A test run in seven stages from startup to report generation. The stage Storage pools is in bold, because this failure shows up there.](images/troubleshooting-pool-csi-filesharepool-setup-fails.drawio.svg)

[Download the editable diagram](images/troubleshooting-pool-csi-filesharepool-setup-fails.drawio.svg) to open it in draw.io. The bold label is the stage of a test run where this failure shows up, and the other stages are grey.

2. Storage pools.

## Terms used in this page

- **Pool CSI**: the IBM Cloud Pool CSI driver, which pools many PVCs as subdirectories of shared VPC file shares.
- **FileSharePool**: the custom resource that tells the Pool CSI driver which shares to pool.

## What's happening

`02-setup-file-storage.sh` fails during Pool CSI setup, or the `bench-pool` StorageClass is not created.

## Why it's happening

- **The CRD is not installed.** The Pool CSI driver is not installed on this cluster. This is expected, and the script skips the setup without an error.
- **The resource group is not detected.** The script tries cluster ConfigMaps, Secrets and the `ibmcloud` CLI in turn.
- **The StorageClass is not auto-created.** The driver creates the StorageClass within 300 seconds.
- **A FileSharePool with the wrong configuration already exists.**

## How to fix it

1. Check the FileSharePool and the StorageClass:

   ```bash
   oc get filesharepools.storage.ibmcloud.io
   oc get sc bench-pool
   ```

2. If the resource group is not detected, set the `POOL_RESOURCE_GROUP` environment variable.
3. If the StorageClass is not created after 300 seconds, check the Pool CSI controller logs:

   ```bash
   oc logs -n kube-system -l app=ibm-vpc-file-csi-controller --tail=50
   ```

4. If a FileSharePool with the wrong configuration exists, delete it and run the script again:

   ```bash
   oc delete filesharepools.storage.ibmcloud.io bench-pool
   ./02-setup-file-storage.sh
   ```

## Next steps

- [All troubleshooting pages](troubleshooting.md)
- [Running Tests](running-tests.md): the normal test run
- [Configuration Reference](configuration-reference.md): the settings named on this page

## Where these come from

The symptoms are the messages that the suite scripts log; see `04-run-tests.sh`, `01-setup-storage-pools.sh` and `lib/` in the test suite files (see [Prepare a ROKS cluster and tools](../guides/prerequisites.md)). The Ceph, ODF and KubeVirt commands are the standard diagnostics: [Red Hat OpenShift Data Foundation documentation](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation), [KubeVirt user guide](https://kubevirt.io/user-guide/) and [Ceph pools](https://docs.ceph.com/en/latest/rados/operations/pools/).
