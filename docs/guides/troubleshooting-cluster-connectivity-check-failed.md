# Why does the suite stop with an oc not authenticated error?

The suite stops at startup when oc is not logged in or the cluster is unreachable. Log in to the cluster and check the connection with oc cluster-info.

![A test run in seven stages from startup to report generation. The stage Startup is in bold, because this failure shows up there.](images/troubleshooting-cluster-connectivity-check-failed.drawio.svg)

[Download the editable diagram](images/troubleshooting-cluster-connectivity-check-failed.drawio.svg) to open it in draw.io. The bold label is the stage of a test run where this failure shows up, and the other stages are grey.

1. Startup.

## Terms used in this page

- **00-config.sh**: the configuration script that every other script loads. It checks the cluster connection at startup.

## What's happening

The script exits at once with `[FATAL] oc CLI not authenticated or cluster unreachable`.

## Why it's happening

`00-config.sh` checks the cluster connection at startup. If `oc cluster-info` fails, the script stops, because it cannot continue with invalid cluster metadata.

## How to fix it

1. Log in to your cluster:

   ```bash
   ibmcloud oc cluster config --cluster <cluster-name> --admin
   # Or
   oc login <cluster-api-url>
   ```

2. Check the connection:

   ```bash
   oc cluster-info
   ```

## Next steps

- [All troubleshooting pages](troubleshooting.md)
- [Running Tests](running-tests.md): the normal test run
- [Configuration Reference](configuration-reference.md): the settings named on this page

## Where these come from

The symptoms are the messages that the suite scripts log; see `04-run-tests.sh`, `01-setup-storage-pools.sh` and `lib/` in the test suite files (see [Prepare a ROKS cluster and tools](../guides/prerequisites.md)). The Ceph, ODF and KubeVirt commands are the standard diagnostics: [Red Hat OpenShift Data Foundation documentation](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation), [KubeVirt user guide](https://kubevirt.io/user-guide/) and [Ceph pools](https://docs.ceph.com/en/latest/rados/operations/pools/).
