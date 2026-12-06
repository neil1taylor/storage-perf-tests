# Why does the test suite report a missing SSH key?

The suite reports a missing SSH key file when ssh-keys/perf-test-key was deleted. The ensure_ssh_key function creates it, or you can create it by hand.

![A test run in seven stages from startup to report generation. The stage SSH is in bold, because this failure shows up there.](images/troubleshooting-ssh-key-not-found.drawio.svg)

[Download the editable diagram](images/troubleshooting-ssh-key-not-found.drawio.svg) to open it in draw.io. The bold label is the stage of a test run where this failure shows up, and the other stages are grey.

5. SSH.

## Terms used in this page

- **ensure_ssh_key**: the shell function in `lib/vm-helpers.sh` that creates the suite's SSH key if it does not exist.

## What's happening

The suite stops with an error about a missing SSH key file.

## Why it's happening

The suite generates the key with `ensure_ssh_key()` on the first run. The key file was deleted after that.

## How to fix it

Create the key again:

```bash
ssh-keygen -t ed25519 -f ./ssh-keys/perf-test-key -N "" -C "perf-test"
```

VMs that were created with the old key still hold the old public key. Delete them and run the test again.

## Next steps

- [All troubleshooting pages](troubleshooting.md)
- [Running Tests](running-tests.md): the normal test run
- [Configuration Reference](configuration-reference.md): the settings named on this page

## Where these come from

The symptoms are the messages that the suite scripts log; see `04-run-tests.sh`, `01-setup-storage-pools.sh` and `lib/` in the test suite files (see [Prepare a ROKS cluster and tools](../guides/prerequisites.md)). The Ceph, ODF and KubeVirt commands are the standard diagnostics: [Red Hat OpenShift Data Foundation documentation](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation), [KubeVirt user guide](https://kubevirt.io/user-guide/) and [Ceph pools](https://docs.ceph.com/en/latest/rados/operations/pools/).
