# How do I resume an interrupted storage test run?

The suite writes a checkpoint after each completed test. Run 04-run-tests.sh with --resume and the run ID to skip every test that already finished.

![A test run in seven stages from startup to report generation. The stage Startup is in bold, because this failure shows up there.](images/troubleshooting-resume-an-interrupted-run.drawio.svg)

[Download the editable diagram](images/troubleshooting-resume-an-interrupted-run.drawio.svg) to open it in draw.io. The bold label is the stage of a test run where this failure shows up, and the other stages are grey.

1. Startup.

## Terms used in this page

- **Checkpoint**: the file `results/<run-id>.checkpoint`, which records each completed test.
- **Run ID**: the identifier that the suite gives a run. It names the run's results folder and log.

## What's happening

A long test run was interrupted, and you want to continue it without running the finished tests again.

## Why it's happening

The suite writes a checkpoint to `results/<run-id>.checkpoint` after each completed test. The checkpoint lists the tests that are done.

## How to fix it

1. Resume the run with its run ID:

   ```bash
   ./04-run-tests.sh --resume <run-id>
   ```

   The script loads the checkpoint file and skips every completed test. If all permutations in a VM group are complete, it skips the whole group and creates no VMs.
2. To preview what would run, add `--dry-run`:

   ```bash
   ./04-run-tests.sh --resume <run-id> --dry-run
   ```

## Next steps

- [All troubleshooting pages](troubleshooting.md)
- [Running Tests](running-tests.md): the normal test run
- [Configuration Reference](configuration-reference.md): the settings named on this page

## Where these come from

The symptoms are the messages that the suite scripts log; see `04-run-tests.sh`, `01-setup-storage-pools.sh` and `lib/` in the test suite files (see [Prepare a ROKS cluster and tools](../guides/prerequisites.md)). The Ceph, ODF and KubeVirt commands are the standard diagnostics: [Red Hat OpenShift Data Foundation documentation](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation), [KubeVirt user guide](https://kubevirt.io/user-guide/) and [Ceph pools](https://docs.ceph.com/en/latest/rados/operations/pools/).
