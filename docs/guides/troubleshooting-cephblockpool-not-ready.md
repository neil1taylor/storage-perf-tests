# Why does a CephBlockPool never become ready in a test run?

A CephBlockPool that never reaches Ready stops its tests. The cause is too few OSDs, an unhealthy Ceph cluster or the wrong ODF namespace.

![A test run in seven stages from startup to report generation. The stage Storage pools is in bold, because this failure shows up there.](images/troubleshooting-cephblockpool-not-ready.drawio.svg)

[Download the editable diagram](images/troubleshooting-cephblockpool-not-ready.drawio.svg) to open it in draw.io. The bold label is the stage of a test run where this failure shows up, and the other stages are grey.

2. Storage pools.

## Terms used in this page

- **CephBlockPool**: the Rook resource that creates a Ceph pool for block volumes.
- **OSD**: object storage daemon, the Ceph process that stores data on one disk.
- **EC pool**: an erasure-coded pool. ec-4-2 splits data into 4 data chunks and 2 coding chunks, so it needs 6 failure domains.

## What's happening

`01-setup-storage-pools.sh` creates the pool, but it never reaches the `Ready` state. `04-run-tests.sh` then skips the pool.

## Why it's happening

- **Not enough OSDs.** An erasure-coded pool needs at least k+m OSDs on separate failure domains. The ec-4-2 pool needs 6 hosts with OSDs.
- **The Ceph cluster is unhealthy.**
- **The ODF namespace is wrong.** `ODF_NAMESPACE` in `00-config.sh` names a namespace other than the one that holds ODF.

## How to fix it

1. Look at the pool and its events:

   ```bash
   oc get cephblockpool -n openshift-storage
   oc describe cephblockpool perf-test-ec-4-2 -n openshift-storage
   ```

2. Check the Ceph health:

   ```bash
   oc exec -n openshift-storage $(oc get pods -n openshift-storage -l app=rook-ceph-tools -o name) -- ceph status
   ```

3. Check that `ODF_NAMESPACE` in `00-config.sh` matches your cluster.
4. If the cause is too few OSDs, reduce the erasure-coding parameters or add more workers.

## Next steps

- [All troubleshooting pages](troubleshooting.md)
- [Running Tests](running-tests.md): the normal test run
- [Configuration Reference](configuration-reference.md): the settings named on this page

## Where these come from

The symptoms are the messages that the suite scripts log; see `04-run-tests.sh`, `01-setup-storage-pools.sh` and `lib/` in the test suite files (see [Prepare a ROKS cluster and tools](../guides/prerequisites.md)). The Ceph, ODF and KubeVirt commands are the standard diagnostics: [Red Hat OpenShift Data Foundation documentation](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation), [KubeVirt user guide](https://kubevirt.io/user-guide/) and [Ceph pools](https://docs.ceph.com/en/latest/rados/operations/pools/).
