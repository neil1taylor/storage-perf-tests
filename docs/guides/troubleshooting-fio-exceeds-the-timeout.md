# Why does fio exit with code 15 or time out in a test VM?

Exit code 15 means systemd stopped fio when TimeoutStartSec ran out. Multi-job profiles at high concurrency on slow pools need a longer timeout.

![A test run in seven stages from startup to report generation. The stage fio is in bold, because this failure shows up there.](images/troubleshooting-fio-exceeds-the-timeout.drawio.svg)

[Download the editable diagram](images/troubleshooting-fio-exceeds-the-timeout.drawio.svg) to open it in draw.io. The bold label is the stage of a test run where this failure shows up, and the other stages are grey.

6. fio.

## Terms used in this page

- **stonewall**: an fio option that makes each job wait for the previous one to finish. Profiles with it run their jobs one after another.
- **SIGTERM**: the signal, number 15, that asks a process to stop.
- **TimeoutStartSec**: the systemd setting that limits how long a service may take to finish starting.

## What's happening

The log shows `fio failed in VM <name> (exit code: 15)` or `fio in VM <name> did not complete within timeout`.

## Why it's happening

Exit code 15 means systemd stopped fio with SIGTERM after `TimeoutStartSec` ran out. It is the systemd service timeout, not an fio error. The timeout runs out for these reasons:

- **Multi-job profiles at high concurrency.** The profiles with `stonewall` (db-oltp, app-server, data-pipeline) run 5 to 6 jobs one after another. At concurrency 10 on slow pools (EC, File CSI), contention slows each job, and the total can exceed the timeout.
- **A large test file on slow storage.** Creating a 4G file takes time on File CSI.
- **A VM that is too small** for a heavy workload.

## How to fix it

1. Increase `FIO_COMPLETION_TIMEOUT` (default 1800 seconds, 30 minutes). For a multi-job profile, use at least:

   ```
   FIO_COMPLETION_TIMEOUT ≥ (FIO_RUNTIME + FIO_RAMP_TIME) × num_stonewall_jobs + 180
   ```

   For a single-job profile (sequential-rw, random-rw, mixed-70-30), `FIO_RUNTIME + FIO_RAMP_TIME + 180` is enough.
2. For a large test file on slow storage, increase `FIO_COMPLETION_TIMEOUT` or decrease `FIO_TEST_FILE_SIZE`.
3. For a VM that is too small, use a larger VM size for the demanding profile.

## Next steps

- [All troubleshooting pages](troubleshooting.md)
- [Running Tests](running-tests.md): the normal test run
- [Configuration Reference](configuration-reference.md): the settings named on this page

## Where these come from

The symptoms are the messages that the suite scripts log; see `04-run-tests.sh`, `01-setup-storage-pools.sh` and `lib/` in the test suite files (see [Prepare a ROKS cluster and tools](../guides/prerequisites.md)). The Ceph, ODF and KubeVirt commands are the standard diagnostics: [Red Hat OpenShift Data Foundation documentation](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation), [KubeVirt user guide](https://kubevirt.io/user-guide/) and [Ceph pools](https://docs.ceph.com/en/latest/rados/operations/pools/).
