# Why can't I open an SSH session to a test VM with virtctl?

virtctl ssh fails or times out when the VM has not finished booting, the SSH key does not match or the pod network is broken. Check each in turn.

![A test run in seven stages from startup to report generation. The stage SSH is in bold, because this failure shows up there.](images/troubleshooting-cannot-ssh-into-a-test-vm.drawio.svg)

[Download the editable diagram](images/troubleshooting-cannot-ssh-into-a-test-vm.drawio.svg) to open it in draw.io. The bold label is the stage of a test run where this failure shows up, and the other stages are grey.

5. SSH.

## Terms used in this page

- **virtctl**: the KubeVirt command-line tool. `virtctl ssh` opens an SSH session to a VM.

## What's happening

`virtctl ssh` fails or times out.

## Why it's happening

- **The VM has not finished booting.** cloud-init is still running.
- **The SSH key does not match.** The key was regenerated between pool setup and the test run.
- **The pod network has a problem.**

## How to fix it

1. Check that the VM is running, that the key exists, and try a verbose connection:

   ```bash
   oc get vmi <vm-name> -n vm-perf-test
   ls -la ssh-keys/perf-test-key
   virtctl ssh --namespace=vm-perf-test --identity-file=./ssh-keys/perf-test-key -v cloud-user@<vm-name>
   ```

2. If cloud-init is still running, wait a minute and retry.
3. If the key was regenerated, delete the VMs and run the test again.
4. Check the pod network:

   ```bash
   oc get pods -n vm-perf-test -l vm.kubevirt.io/name=<vm-name>
   ```

## Next steps

- [All troubleshooting pages](troubleshooting.md)
- [Running Tests](running-tests.md): the normal test run
- [Configuration Reference](configuration-reference.md): the settings named on this page

## Where these come from

The symptoms are the messages that the suite scripts log; see `04-run-tests.sh`, `01-setup-storage-pools.sh` and `lib/` in the test suite files (see [Prepare a ROKS cluster and tools](../guides/prerequisites.md)). The Ceph, ODF and KubeVirt commands are the standard diagnostics: [Red Hat OpenShift Data Foundation documentation](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation), [KubeVirt user guide](https://kubevirt.io/user-guide/) and [Ceph pools](https://docs.ceph.com/en/latest/rados/operations/pools/).
