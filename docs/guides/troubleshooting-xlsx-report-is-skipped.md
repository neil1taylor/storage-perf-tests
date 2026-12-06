# Why does the report script skip the XLSX report?

The report script skips XLSX output when the openpyxl Python library is not installed. Install it with pip3 to enable XLSX reports.

![A test run in seven stages from startup to report generation. The stage Reports is in bold, because this failure shows up there.](images/troubleshooting-xlsx-report-is-skipped.drawio.svg)

[Download the editable diagram](images/troubleshooting-xlsx-report-is-skipped.drawio.svg) to open it in draw.io. The bold label is the stage of a test run where this failure shows up, and the other stages are grey.

7. Reports.

## Terms used in this page

- **openpyxl**: the Python library that writes XLSX files.
- **XLSX**: the Microsoft Excel workbook format.

## What's happening

The log shows `openpyxl not installed — skipping XLSX report`.

## Why it's happening

XLSX generation is optional. Without `openpyxl`, the report script writes only the HTML and Markdown reports.

## How to fix it

Install `openpyxl`:

```bash
pip3 install openpyxl
```

## Next steps

- [All troubleshooting pages](troubleshooting.md)
- [Running Tests](running-tests.md): the normal test run
- [Configuration Reference](configuration-reference.md): the settings named on this page

## Where these come from

The symptoms are the messages that the suite scripts log; see `04-run-tests.sh`, `01-setup-storage-pools.sh` and `lib/` in the test suite files (see [Prepare a ROKS cluster and tools](../guides/prerequisites.md)). The Ceph, ODF and KubeVirt commands are the standard diagnostics: [Red Hat OpenShift Data Foundation documentation](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation), [KubeVirt user guide](https://kubevirt.io/user-guide/) and [Ceph pools](https://docs.ceph.com/en/latest/rados/operations/pools/).
