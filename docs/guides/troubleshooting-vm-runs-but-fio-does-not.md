# Why does a test VM run but its fio service never finish?

A VM in the Running state whose fio service never completes has a failed cloud-init, a bad fio job file or an unmounted data disk. Check inside the VM.

![A test run in seven stages from startup to report generation. The stage VM boot is in bold, because this failure shows up there.](images/troubleshooting-vm-runs-but-fio-does-not.drawio.svg)

[Download the editable diagram](images/troubleshooting-vm-runs-but-fio-does-not.drawio.svg) to open it in draw.io. The bold label is the stage of a test run where this failure shows up, and the other stages are grey.

4. VM boot.

## Terms used in this page

- **cloud-init**: the tool that configures a VM on first boot. The suite uses it to install fio and write the job file.
- **virtctl**: the KubeVirt command-line tool. `virtctl ssh` opens an SSH session to a VM.

## What's happening

The VM reaches the `Running` state, but the `perf-test.service` fio service never completes.

## Why it's happening

- **cloud-init failed,** so fio was never installed.
- **The fio job file is empty or malformed,** because of a rendering error in the template pipeline.
- **The data disk is not mounted.** The PVC is bound but is not mounted at `/mnt/data`.

## How to fix it

1. Open an SSH session to the VM and check the service and the files:

   ```bash
   virtctl ssh --namespace=vm-perf-test --identity-file=./ssh-keys/perf-test-key cloud-user@<vm-name>

   # Inside the VM:
   systemctl status perf-test.service
   journalctl -u perf-test.service
   cat /opt/perf-test/fio-job.fio
   ls -la /mnt/data/
   ```

2. Check whether cloud-init finished:

   ```bash
   cloud-init status --long
   cat /var/log/cloud-init-output.log
   ```

3. Check that the data disk is mounted:

   ```bash
   lsblk
   mount | grep data
   ```

## Next steps

- [All troubleshooting pages](troubleshooting.md)
- [Running Tests](running-tests.md): the normal test run
- [Configuration Reference](configuration-reference.md): the settings named on this page

## Where these come from

The symptoms are the messages that the suite scripts log; see `04-run-tests.sh`, `01-setup-storage-pools.sh` and `lib/` in the test suite files (see [Prepare a ROKS cluster and tools](../guides/prerequisites.md)). The Ceph, ODF and KubeVirt commands are the standard diagnostics: [Red Hat OpenShift Data Foundation documentation](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation), [KubeVirt user guide](https://kubevirt.io/user-guide/) and [Ceph pools](https://docs.ceph.com/en/latest/rados/operations/pools/).
