# Why does SSH to a test VM time out during a test run?

The suite gives each virtctl ssh call a timeout. A call fails when the VM is unresponsive after a kernel panic, an OOM kill, an I/O stall or a network fault.

![A test run in seven stages from startup to report generation. The stage SSH is in bold, because this failure shows up there.](images/troubleshooting-ssh-times-out-during-a-test-run.drawio.svg)

[Download the editable diagram](images/troubleshooting-ssh-times-out-during-a-test-run.drawio.svg) to open it in draw.io. The bold label is the stage of a test run where this failure shows up, and the other stages are grey.

5. SSH.

## Terms used in this page

- **OOM kill**: the kernel stops a process because the VM ran out of memory.
- **virt-launcher**: the pod that runs one VM's QEMU process.

## What's happening

The log shows `unknown` for the service status, or the fio job replacement or result collection fails.

## Why it's happening

All `virtctl ssh` calls in the suite have a 30-second timeout, and 60 seconds for data transfers such as result collection. If a VM becomes unresponsive, the call fails instead of hanging. A VM becomes unresponsive for one of these reasons:

- **A kernel panic or an OOM kill.**
- **A storage I/O stall.** A heavy fio workload can stall the VM's root file system. This usually resolves when the fio test ends.
- **A network partition** in the test namespace.

## How to fix it

1. Check the virt-launcher pod logs for a kernel panic or an OOM kill:

   ```bash
   oc get pods -n vm-perf-test -l vm.kubevirt.io/name=<vm-name>
   oc logs -n vm-perf-test <virt-launcher-pod> -c compute
   ```

2. For an I/O stall, wait for the fio test to end.
3. Check the pod networking in the test namespace.

## Next steps

- [All troubleshooting pages](troubleshooting.md)
- [Running Tests](running-tests.md): the normal test run
- [Configuration Reference](configuration-reference.md): the settings named on this page

## Where these come from

The symptoms are the messages that the suite scripts log; see `04-run-tests.sh`, `01-setup-storage-pools.sh` and `lib/` in the test suite files (see [Prepare a ROKS cluster and tools](../guides/prerequisites.md)). The Ceph, ODF and KubeVirt commands are the standard diagnostics: [Red Hat OpenShift Data Foundation documentation](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation), [KubeVirt user guide](https://kubevirt.io/user-guide/) and [Ceph pools](https://docs.ceph.com/en/latest/rados/operations/pools/).
