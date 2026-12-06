# Read the VM storage performance test suite documentation

Find the concept pages, guides, findings and architecture notes for testing VM storage on IBM Cloud ROKS with OpenShift Virtualization, ODF and File CSI.

This documentation covers how to understand, run and interpret the VM storage performance benchmarking suite for IBM Cloud ROKS with OpenShift Virtualization.

![Four documentation sections: concepts lead to guides, guides lead to findings, and architecture and the glossary sit beside them.](images/index.drawio.svg)

[Download the editable diagram](images/index.drawio.svg) to open and change it in draw.io. Every label is bold and numbered because each box is a section of this documentation; nothing is grey because the page shows no earlier context.

1. Concepts learn the technology
2. Guides run and read the tests
3. Findings results and comparisons
4. Architecture how the suite works
5. Glossary look up a term

## Terms used in this page

- **ROKS (Red Hat OpenShift on IBM Cloud)**: IBM's managed OpenShift service. IBM runs the control plane; you run the workers.
- **OpenShift Virtualization**: The OpenShift feature, built on KubeVirt, that runs virtual machines as pods.
- **ODF (OpenShift Data Foundation)**: Red Hat's storage layer for OpenShift. It runs Ceph on the cluster workers.
- **File CSI**: The IBM Cloud VPC File Storage driver for Kubernetes. It gives NFS-backed volumes.
- **fio (Flexible I/O Tester)**: The benchmark tool the suite runs inside each VM.


## Get the test suite

The guides run a set of scripts: `00-config.sh` to `10-run-scale-test-tuned.sh`, `run-all.sh`, and the `lib/`, `fio-profiles/`, `cloud-init/` and `vm-templates/` folders. Download them from this page as one file, [storage-perf-tests.tar.gz](storage-perf-tests.tar.gz). Unpack it: the files are in a folder named `storage-perf-tests`. [Prepare a ROKS cluster and tools](guides/prerequisites.md) lists the other requirements.

## Who Is This For?

- **Just want the bottom line — which settings actually matter?** See [ODF Performance Best Practices](guides/odf-performance-best-practices.md), which opens with a plain-language summary of the settings that matter.
- **New to Kubernetes/OpenShift?** Start with the [Concepts](#concepts) section.
- **Setting up an ODF cluster for VM workloads?** See [ODF Performance Best Practices](guides/odf-performance-best-practices.md).
- **Want to create a custom Ceph pool?** See the [CephBlockPool Setup Guide](guides/ceph-pool-setup.md).
- **Want to quickly rank all StorageClasses?** See `--rank` mode in [Running Tests](guides/running-tests.md#storageclass-ranking).
- **Ready to run tests?** Jump to the [Guides](#guides) section.
- **Want to understand the code?** See the [Architecture](#architecture) section.
- **Looking up a term?** Check the [Glossary](glossary.md).

## Suggested Reading Path

If you are new to the technology stack, read the pages in this order:

1. [Kubernetes Basics](concepts/kubernetes-basics.md) — Clusters, pods, namespaces
2. [OpenShift Overview](concepts/openshift-overview.md) — OpenShift vs Kubernetes, ROKS
3. [Storage in Kubernetes](concepts/storage-in-kubernetes.md) — PVs, PVCs, StorageClasses
4. [Ceph and ODF](concepts/ceph-and-odf.md) — The storage backend
5. [Erasure Coding Explained](concepts/erasure-coding-explained.md) — EC vs replication
6. [Failure Domains and Topology](concepts/failure-domains-and-topology.md) — CRUSH, racks, node placement
7. [OpenShift Virtualization](concepts/openshift-virtualization.md) — Running VMs on Kubernetes
8. [fio Benchmarking](concepts/fio-benchmarking.md) — The I/O testing tool
9. [CephBlockPool Setup](guides/ceph-pool-setup.md) — Creating custom pools (practical, hands-on)
10. [Prerequisites](guides/prerequisites.md) — Setting up your environment
11. [Running Tests](guides/running-tests.md) — Step-by-step walkthrough
12. [Understanding Results](guides/understanding-results.md) — Reading the output

## Concepts

Foundational knowledge for understanding the technology stack.

| Document | What You'll Learn |
|----------|-------------------|
| [Kubernetes Basics](concepts/kubernetes-basics.md) | Clusters, nodes, pods, namespaces, labels, YAML manifests |
| [OpenShift Overview](concepts/openshift-overview.md) | OpenShift vs Kubernetes, operators, IBM Cloud ROKS, bare metal workers |
| [Storage in Kubernetes](concepts/storage-in-kubernetes.md) | PersistentVolumes, PVCs, StorageClasses, CSI drivers (ODF, File, Block, Pool), dynamic provisioning |
| [Ceph and ODF](concepts/ceph-and-odf.md) | Ceph architecture, ODF/Rook-Ceph, replicated pools, erasure-coded pools, CephFS |
| [Erasure Coding Explained](concepts/erasure-coding-explained.md) | How EC works, storage efficiency, fault tolerance, performance trade-offs |
| [Failure Domains and Topology](concepts/failure-domains-and-topology.md) | CRUSH hierarchy, ROKS rack assignment, node placement, failureDomain options |
| [OpenShift Virtualization](concepts/openshift-virtualization.md) | KubeVirt, VMs on Kubernetes, DataVolumes, cloud-init, virtctl |
| [fio Benchmarking](concepts/fio-benchmarking.md) | fio parameters, I/O patterns, IOPS, bandwidth, latency metrics |

## Guides

Practical how-to documentation for running and customizing the test suite.

| Document | What You'll Learn |
|----------|-------------------|
| [Prerequisites](guides/prerequisites.md) | Cluster setup, CLI tools, operator installation, verification |
| [Configuration Reference](guides/configuration-reference.md) | Every parameter in `00-config.sh` fully documented |
| [Running Tests](guides/running-tests.md) | Step-by-step test execution walkthrough |
| [Understanding Results](guides/understanding-results.md) | Reading fio JSON, CSV columns, HTML dashboard, analysis tips |
| [ODF Performance Best Practices](guides/odf-performance-best-practices.md) | Consolidated cluster-setup guidance for VM workloads: StorageClass, resourceProfile, replication, OSD resources, with the experiment behind each setting |
| [CephBlockPool Setup](guides/ceph-pool-setup.md) | Correct pool configuration, PG autoscaler, OOB-aligned settings |
| [Latency Patterns](guides/latency-patterns.md) | Read/write asymmetry, Ceph vs NFS vs EC tradeoffs, ranking interpretation |
| [Comparing Runs](guides/comparing-runs.md) | End-to-end comparison workflow, delta calculation, A/B testing patterns |
| [Customization](guides/customization.md) | Adding pools, profiles, VM sizes, adjusting parameters |
| [Troubleshooting](guides/troubleshooting.md) | Common failures and how to fix them |
| [VSI Storage Testing Guide](guides/vsi-storage-testing-guide.md) | VSI bandwidth constraints, IOPS tiers, ODF sizing for realistic benchmarks |

## Findings and comparisons

Results from this suite and from other teams. The last row was not reproduced by this suite.

| Document | What You'll Learn |
|----------|-------------------|
| [Compare ODF on multi-zone, single-zone and compact clusters](odf-cluster-comparison.md) | RBD write IOPS on multi-zone, single-zone and compact ROKS clusters with the same OSD count |
| [Read the szocp cluster baseline for ODF testing](szocp-cluster-baseline.md) | Pod-level fio baseline for a 3-node compact cluster with 24 NVMe OSDs |
| [Compare ROKS and VMware VCF storage performance for VMs](examples/roks-vs-vcf-comparison.md) | ROKS with ODF block storage against VMware VCF on vSAN ESA |
| [Compare ODF replication, resource profile and scale on ROKS](examples/odf-replication-scale-comparison.md) | File CSI against ODF at 500 IOPS per VM, and the effect of replication and resource profile |
| [Tune ODF OSD resources on ROKS to lift VM IOPS](examples/odf-osd-resource-tuning-2026-06-04.md) | Effect of per-OSD CPU on IOPS and write p99 at 32 VMs |
| [Choose ODF and Ceph tuning changes to cut write latency](examples/odf-ceph-tuning-candidates-2026-06-04.md) | Tuning paths that survive operator reverts, and their expected effect |
| [Test iothreads and Ceph settings on ODF rep3-virt](examples/odf-ceph-tuning-followup-2026-06-06.md) | Effect of VM IOThreads and Ceph scheduler settings on p99 latency |
| [Install the VPC File CSI driver on self-managed OpenShift](install-ibm-vpc-file-csi.md) | Installing the IBM Cloud VPC File CSI driver and confirming it provisions a share |
| [Compare ODF replica, EC and OSD sizing in IBM team notes](examples/vpcmigrationfactory-odf-findings-2026-10-17.md) | EC against 3-way replica, ODF 4.20 against 4.21, a 303-VM scale test, worker settings, MZR against SZR (from IBM Box notes, not reproduced) |

## Architecture

Deep-dive into how the test suite works internally.

| Document | What You'll Learn |
|----------|-------------------|
| [Project Architecture](architecture/project-architecture.md) | Design philosophy, script pipeline, library functions, error handling |
| [Test Matrix Explained](architecture/test-matrix-explained.md) | The test matrix dimensions, VM reuse optimization, permutation counting, quick mode |
| [fio Profiles Reference](architecture/fio-profiles-reference.md) | All 6 fio profiles with per-job details and real-world analogies |
| [Parallel Execution](architecture/parallel-execution.md) | Pool-level dispatch, auto-scaling, per-pool isolation, signal handling |
| [Template Rendering](architecture/template-rendering.md) | The fio profile → cloud-init → VM template → oc apply pipeline |

## Next steps

- [Kubernetes Basics](concepts/kubernetes-basics.md) — start with the concepts if the platform is new
- [Prerequisites](guides/prerequisites.md) — prepare a cluster and tools to run the tests
- [Glossary](glossary.md) — look up a term

## Where these come from

- [IBM Cloud Red Hat OpenShift documentation](https://cloud.ibm.com/docs/openshift)
- [Red Hat OpenShift Data Foundation documentation](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation)
- [KubeVirt user guide](https://kubevirt.io/user-guide/)
- [fio documentation](https://fio.readthedocs.io/en/latest/fio_doc.html)
