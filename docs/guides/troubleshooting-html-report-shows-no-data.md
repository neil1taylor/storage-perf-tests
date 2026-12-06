# Why does the HTML report show no data in its charts?

The HTML dashboard loads but its charts are empty. The usual cause is an empty or malformed CSV. Check the browser console for errors.

![A test run in seven stages from startup to report generation. The stage Reports is in bold, because this failure shows up there.](images/troubleshooting-html-report-shows-no-data.drawio.svg)

[Download the editable diagram](images/troubleshooting-html-report-shows-no-data.drawio.svg) to open it in draw.io. The bold label is the stage of a test run where this failure shows up, and the other stages are grey.

7. Reports.

## Terms used in this page

- **Dashboard**: the HTML report that `06-generate-report.sh` writes. It draws its charts from the results CSV.

## What's happening

The dashboard loads, but its charts are empty.

## Why it's happening

The most common cause is an empty or malformed CSV, which the charts read.

## How to fix it

1. Open the browser developer console (F12) and look for JavaScript errors.
2. Check the CSV. See [Why does 05-collect-results.sh produce an empty CSV?](troubleshooting-results-csv-is-empty.md).

## Next steps

- [All troubleshooting pages](troubleshooting.md)
- [Running Tests](running-tests.md): the normal test run
- [Configuration Reference](configuration-reference.md): the settings named on this page

## Where these come from

The symptoms are the messages that the suite scripts log; see `04-run-tests.sh`, `01-setup-storage-pools.sh` and `lib/` in the test suite files (see [Prepare a ROKS cluster and tools](../guides/prerequisites.md)). The Ceph, ODF and KubeVirt commands are the standard diagnostics: [Red Hat OpenShift Data Foundation documentation](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation), [KubeVirt user guide](https://kubevirt.io/user-guide/) and [Ceph pools](https://docs.ceph.com/en/latest/rados/operations/pools/).
