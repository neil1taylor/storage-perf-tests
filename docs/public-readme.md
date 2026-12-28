# Storage performance tests for OpenShift Virtualization

This is a set of shell scripts that benchmark storage for virtual machines on OpenShift Virtualization. It creates test VMs on each storage option you want to compare, runs fio inside them, collects the results and writes HTML, Markdown and Excel reports. The storage options it knows are OpenShift Data Foundation (ODF) Ceph pools (replicated, erasure coded and CephFS), IBM Cloud File CSI, IBM Cloud Pool CSI and IBM Cloud Block CSI.

The repository also holds the guides, concept pages and example reports that go with the scripts. They explain how to prepare a cluster, run the tests, read the results and tune ODF.

This is not an IBM product. It is not supported by IBM or by Red Hat.

## Status

Working, not released: there are no version numbers, packages or release files. The scripts were developed against two clusters: a 3-node bare metal Red Hat OpenShift on IBM Cloud (ROKS) cluster with ODF, and a self-managed 3-node OpenShift cluster with ODF. The results in the guides come from those clusters. Another cluster, with other hardware or another ODF version, gives different numbers. Run one pool after another, the full test matrix takes at least 27 hours per storage option, about 16 days for 14 of them (calculated, not measured). A quick run takes at least 3 to 4 hours.

The scripts create and delete VMs, volumes and storage classes. Run them only on a cluster you can afford to disturb, not on a production cluster.

## Requirements

- An OpenShift cluster with OpenShift Virtualization installed. The guides use ROKS with bare metal workers and local NVMe drives.
- ODF installed with Ceph healthy, to test the ODF pools.
- `oc` signed in to the cluster with a cluster administrator account.
- `virtctl`, to reach the test VMs over SSH.
- Bash 4.4 or later (macOS ships 3.2, which cannot run the scripts).
- `jq`, and Python 3 with `openpyxl` for the Excel report.

The guide [Prepare a ROKS cluster and tools](docs/guides/prerequisites.md) lists the cluster settings, the tools and a checklist.

## Get the scripts

```
git clone https://github.com/commsology/storage-perf-tests.git
cd storage-perf-tests
```

There is nothing to build. Every command runs from the top folder.

## Run the tests

```
vi 00-config.sh                 # review the settings
./01-setup-storage-pools.sh     # create the ODF pools and storage classes
./02-setup-file-storage.sh      # find the IBM Cloud File storage classes
./04-run-tests.sh --quick       # a short run first
./05-collect-results.sh         # combine the fio output into a CSV file
./06-generate-report.sh         # write the reports
./07-cleanup.sh                 # remove the test VMs and volumes
```

`./run-all.sh` runs the whole pipeline in one command. `./04-run-tests.sh --pool rep3` tests one pool. `./07-cleanup.sh --all --dry-run` shows what a full clean-up would remove. [Run the storage performance test suite on ROKS](docs/guides/running-tests.md) describes each script and option, and [Look up every 00-config.sh setting](docs/guides/configuration-reference.md) lists every setting.

To run the offline tests, which need no cluster:

```
./tests/run-offline.sh
```

## What is in this repository

| Path | Contents |
|---|---|
| `00-config.sh` to `10-run-scale-test-tuned.sh`, `run-all.sh` | The test pipeline |
| `lib/`, `fio-profiles/`, `cloud-init/`, `vm-templates/` | Helper functions, fio job files, the VM start-up script and the VM manifest |
| `migration/` | A script that moves a VM from one storage class to another |
| `provision/` | A script that creates a ROKS cluster with the ODF and OpenShift Virtualization add-ons |
| `tests/` | Offline tests and cluster smoke tests |
| `docs/` | Guides, concepts, architecture pages and example reports |

## Guides and results

The guides, concept pages, architecture pages and example results are at [www.commsology.com/guides/storage-perf-tests](https://www.commsology.com/guides/storage-perf-tests/). The same pages are in the `docs/` folder here, starting at [docs/index.md](docs/index.md).

## Contributions

This repository does not accept pull requests or issues. It is published from a separate source repository, and each publish replaces the files here. Use the contact details on [commsology.com](https://www.commsology.com) to get in touch.

## Licence

Apache-2.0. See `LICENSE`.
