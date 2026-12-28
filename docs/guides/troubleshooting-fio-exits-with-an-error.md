# Why does fio exit with a non-zero code in a test VM?

A non-zero fio exit code in the service status comes from a full disk, a permission error on /mnt/data or a malformed job file. Read the service log.

![A test run in seven stages from startup to report generation. The stage fio is in bold, because this failure shows up there.](images/troubleshooting-fio-exits-with-an-error.drawio.svg)

[Download the editable diagram](images/troubleshooting-fio-exits-with-an-error.drawio.svg) to open it in draw.io. The bold label is the stage of a test run where this failure shows up, and the other stages are grey.

6. fio.

## Terms used in this page

- **FIO_TEST_FILE_SIZE**: the setting for the size of the file that each fio job writes.
- **FIO_NUMJOBS**: the setting for how many fio jobs write at the same time.

## What's happening

The service status of `perf-test.service` shows a non-zero exit code.

## Why it's happening

- **The disk is full.** The test file size exceeds the PVC size.
- **A permission error.** fio cannot write to `/mnt/data`.
- **The fio job file has a syntax error.**

## How to fix it

1. Read the service log:

   ```bash
   virtctl ssh ... cloud-user@<vm-name> -- journalctl -u perf-test.service
   ```

2. For a full disk, make `FIO_TEST_FILE_SIZE × FIO_NUMJOBS` smaller than `PVC_SIZE`. For 4G × 4 = 16G, the PVC must be at least 20Gi to allow for overhead.
3. For a syntax error, test the job file locally:

   ```bash
   fio --parse-only <file.fio>
   ```

## Next steps

- [All troubleshooting pages](troubleshooting.md)
- [Running Tests](running-tests.md): the normal test run
- [Configuration Reference](configuration-reference.md): the settings named on this page

## Where these come from

The symptoms are the messages that the suite scripts log; see `04-run-tests.sh`, `01-setup-storage-pools.sh` and `lib/` in the test suite files (see [Prepare a ROKS cluster and tools](../guides/prerequisites.md)). The Ceph, ODF and KubeVirt commands are the standard diagnostics: [Red Hat OpenShift Data Foundation documentation](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation), [KubeVirt user guide](https://kubevirt.io/user-guide/) and [Ceph pools](https://docs.ceph.com/en/latest/rados/operations/pools/).
