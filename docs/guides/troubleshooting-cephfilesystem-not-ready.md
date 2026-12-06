# Why does a CephFilesystem not become ready in a test run?

A CephFilesystem whose MDS pods do not start leaves its pool out of the run. The causes are an ODF limit, a slow MDS start or too few node resources.

![A test run in seven stages from startup to report generation. The stage Storage pools is in bold, because this failure shows up there.](images/troubleshooting-cephfilesystem-not-ready.drawio.svg)

[Download the editable diagram](images/troubleshooting-cephfilesystem-not-ready.drawio.svg) to open it in draw.io. The bold label is the stage of a test run where this failure shows up, and the other stages are grey.

2. Storage pools.

## Terms used in this page

- **CephFilesystem**: the Rook resource that creates a Ceph file system with its metadata servers.
- **MDS**: metadata server, the Ceph process that serves the file system's directory tree.

## What's happening

`01-setup-storage-pools.sh` creates the CephFilesystem, but its MDS pods do not start, or the pool is skipped.

## Why it's happening

- **ODF limits the cluster to one CephFilesystem.** Some ODF versions allow a single CephFilesystem per cluster. If `cephfs-rep3` (the out-of-the-box one) exists, creating `cephfs-rep2` can fail. The script catches and logs the error, and `cephfs-rep3` still works.
- **The MDS pods start slowly.** A custom CephFilesystem needs MDS pod initialisation of up to `MDS_READY_TIMEOUT=300s`.
- **The nodes lack resources.** MDS pods need CPU and memory.

## How to fix it

1. Check the file system and its MDS pods:

   ```bash
   oc get cephfilesystem -n openshift-storage
   oc get pods -n openshift-storage | grep mds
   ```

2. If the MDS pods start but take longer than 300 seconds, increase `MDS_READY_TIMEOUT`.
3. Check the CPU and memory that the nodes have free.

## Next steps

- [All troubleshooting pages](troubleshooting.md)
- [Running Tests](running-tests.md): the normal test run
- [Configuration Reference](configuration-reference.md): the settings named on this page

## Where these come from

The symptoms are the messages that the suite scripts log; see `04-run-tests.sh`, `01-setup-storage-pools.sh` and `lib/` in the test suite files (see [Prepare a ROKS cluster and tools](../guides/prerequisites.md)). The Ceph, ODF and KubeVirt commands are the standard diagnostics: [Red Hat OpenShift Data Foundation documentation](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation), [KubeVirt user guide](https://kubevirt.io/user-guide/) and [Ceph pools](https://docs.ceph.com/en/latest/rados/operations/pools/).
