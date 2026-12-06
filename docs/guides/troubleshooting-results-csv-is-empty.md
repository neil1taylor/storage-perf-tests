# Why does 05-collect-results.sh produce an empty CSV?

A CSV with only a header row means the run left no usable fio JSON files. Check that the JSON files exist and hold valid data.

![A test run in seven stages from startup to report generation. The stage Reports is in bold, because this failure shows up there.](images/troubleshooting-results-csv-is-empty.drawio.svg)

[Download the editable diagram](images/troubleshooting-results-csv-is-empty.drawio.svg) to open it in draw.io. The bold label is the stage of a test run where this failure shows up, and the other stages are grey.

7. Reports.

## Terms used in this page

- **fio JSON**: the result file that fio writes with `--output-format=json`. The suite names it `*-fio.json`.

## What's happening

`05-collect-results.sh` produces a CSV that has only the header row.

## Why it's happening

- **The run collected no fio JSON files.** The SSH step of the run failed.
- **The JSON files are empty or malformed.** A collection error occurred.

## How to fix it

1. Check that fio JSON files exist, and that they hold valid JSON:

   ```bash
   find results/ -name "*-fio.json" | head -5
   cat results/rep3/small/150Gi/1/random-rw/4k/*-fio.json | jq '.jobs | length'
   ```

2. If no JSON files exist, find why the run did not collect results. See [Why does SSH to a test VM time out during a test run?](troubleshooting-ssh-times-out-during-a-test-run.md).
3. If the files are empty or malformed, collect the results again.

## Next steps

- [All troubleshooting pages](troubleshooting.md)
- [Running Tests](running-tests.md): the normal test run
- [Configuration Reference](configuration-reference.md): the settings named on this page

## Where these come from

The symptoms are the messages that the suite scripts log; see `04-run-tests.sh`, `01-setup-storage-pools.sh` and `lib/` in the test suite files (see [Prepare a ROKS cluster and tools](../guides/prerequisites.md)). The Ceph, ODF and KubeVirt commands are the standard diagnostics: [Red Hat OpenShift Data Foundation documentation](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation), [KubeVirt user guide](https://kubevirt.io/user-guide/) and [Ceph pools](https://docs.ceph.com/en/latest/rados/operations/pools/).
