# Look up terms in the ROKS VM storage test suite

Definitions for the Kubernetes, OpenShift, Ceph, ODF, IBM Cloud storage, test suite and fio terms used in the VM storage performance docs, in six groups.

[Back to Index](index.md)

The terms are grouped by the layer they belong to. Each entry links to the page that explains it in context.

![The six glossary sections in page order, from Kubernetes and OpenShift terms through Ceph, ODF tuning, IBM Cloud storage and test suite terms to fio and measurement terms.](images/glossary.drawio.svg)

[Download the editable diagram](images/glossary.drawio.svg) to open and change it in draw.io. Every label is bold and numbered because each box is a section of this page; nothing is grey because the page shows no earlier context.

1. Kubernetes and OpenShift terms
2. Ceph storage terms
3. ODF tuning terms
4. IBM Cloud storage terms
5. Test suite terms
6. fio and measurement terms

## Kubernetes and OpenShift terms

**Access Mode** — Defines how a PVC can be mounted. `ReadWriteOnce` (RWO) allows one node; `ReadWriteMany` (RWX) allows multiple nodes. This project uses RWO for VM data disks. See [Storage in Kubernetes](concepts/storage-in-kubernetes.md).

**CDI (Containerized Data Importer)** — A Kubernetes controller that provisions VM disk images into PVCs. Used by DataVolumes to clone root disks from pre-cached DataSources. CDI converts qcow2 source images to raw format during import to avoid metadata translation overhead. See [OpenShift Virtualization](concepts/openshift-virtualization.md).

**Cloud-init** — An industry-standard tool for VM instance initialization. This project uses cloud-init to install fio, write a benchmark script, and create a systemd service that runs the test automatically on boot. See [OpenShift Virtualization](concepts/openshift-virtualization.md).

**CSI (Container Storage Interface)** — A standard API that allows storage vendors to provide plugins for Kubernetes. ODF uses CSI drivers for Ceph RBD and CephFS; IBM Cloud provides CSI drivers for VPC file storage, VPC block storage, and Pool CSI (FileSharePool). See [Storage in Kubernetes](concepts/storage-in-kubernetes.md).

**DataVolume** — A KubeVirt/CDI custom resource that combines a PVC with a source reference (e.g., a DataSource pointing to a pre-cached golden image). Used for VM root disks. This project uses the CDI `storage:` API (rather than `pvc:`) so CDI can determine the optimal access mode and volume mode from the StorageProfile, enabling fast CSI cloning on Ceph RBD. See [OpenShift Virtualization](concepts/openshift-virtualization.md).

**disk.img** — The raw disk image file that KubeVirt creates inside a filesystem-mode PVC to represent a VM's virtual disk. QEMU opens this file and presents it to the guest as a block device. With block-mode PVCs, no `disk.img` file is needed — the block device is passed directly to QEMU. See [How Storage Reaches the VM](concepts/openshift-virtualization.md#how-storage-reaches-the-vm).

**iothreads** — A KubeVirt VM-template optimisation that gives each data disk its own background dispatch thread instead of queuing I/O through the VM's shared emulator thread. Enabled by setting `ioThreadsPolicy: auto` plus `dedicatedIOThread: true` and `blockMultiQueue: true` on the data disk. The guide reports a 25 to 69% lower worst-case tail latency with negligible IOPS cost. The suite's VM template enables it by default. See [Step 4 in ODF Performance Best Practices](guides/odf-performance-best-practices.md).

**KubeVirt** — The Kubernetes operator that enables running traditional VMs alongside containers. OpenShift Virtualization is Red Hat's distribution of KubeVirt. See [OpenShift Virtualization](concepts/openshift-virtualization.md).

**Namespace** — A Kubernetes mechanism for isolating groups of resources. This project creates resources in the `vm-perf-test` namespace. See [Kubernetes Basics](concepts/kubernetes-basics.md).

**Operator** — A Kubernetes pattern for automating application lifecycle management. ODF and OpenShift Virtualization are both installed as operators. See [OpenShift Overview](concepts/openshift-overview.md).

**PV (PersistentVolume)** — A piece of storage in a Kubernetes cluster, provisioned by an administrator or dynamically via a StorageClass. See [Storage in Kubernetes](concepts/storage-in-kubernetes.md).

**PVC (PersistentVolumeClaim)** — A request for storage by a pod or VM. Binds to a PV. This project tests PVC sizes of 150Gi, 500Gi, and 1000Gi (minimum 150Gi for IBM Cloud File dp2 3000-IOPS compatibility). See [Storage in Kubernetes](concepts/storage-in-kubernetes.md).

**ROKS (Red Hat OpenShift on IBM Cloud)** — IBM's managed OpenShift service. This project runs on ROKS with bare metal bx3d workers that have local NVMe drives for ODF. See [OpenShift Overview](concepts/openshift-overview.md).

**StorageClass** — A Kubernetes resource that defines *how* storage is provisioned. Maps to a CSI driver and configuration parameters. See [Storage in Kubernetes](concepts/storage-in-kubernetes.md).

**virtctl** — The KubeVirt CLI tool for managing VMs. Used in this project for SSH access to running VMs to collect fio results. See [OpenShift Virtualization](concepts/openshift-virtualization.md).

**VM (VirtualMachine)** — In KubeVirt, a custom resource that defines a persistent virtual machine. The VM resource manages the lifecycle of VMI (VirtualMachineInstance) objects. See [OpenShift Virtualization](concepts/openshift-virtualization.md).

**VMI (VirtualMachineInstance)** — The running instance of a KubeVirt VM. Analogous to a pod for containers. See [OpenShift Virtualization](concepts/openshift-virtualization.md).

**volumeMode** — A PVC field that determines how storage is presented to the pod. `Filesystem` (default) mounts a directory; `Block` exposes a raw block device. For VMs, filesystem-mode PVCs use a `disk.img` file as the virtual disk (file-on-filesystem indirection), while block-mode PVCs pass the device directly to QEMU. See [Volume Modes](concepts/storage-in-kubernetes.md#volume-modes).

## Ceph storage terms

**BlueStore** — Ceph's native OSD storage backend (replaced FileStore in Ceph Luminous). Runs as part of each OSD process and manages on-disk layout, metadata (in an embedded RocksDB), and an in-memory cache whose size is governed by `osd_memory_target`. All OSDs in this project use BlueStore.

**CephBlockPool** — A Ceph storage pool definition in ODF for RBD block storage. Each pool has a replication or erasure coding policy. The test suite creates custom pools with the `perf-test-` prefix. See [Ceph and ODF](concepts/ceph-and-odf.md).

**CephFilesystem** — A Ceph filesystem definition in ODF, providing POSIX-compatible shared storage via CephFS. Each CephFilesystem has a metadata pool (always 3-replica for safety) and one or more data pools. The test suite tests `cephfs-rep3` (OOB) and optionally `cephfs-rep2` (custom, 2-replica data pool). See [Ceph and ODF](concepts/ceph-and-odf.md).

**CRUSH (Controlled Replication Under Scalable Hashing)** — Ceph's algorithm for determining which OSDs store which data. CRUSH uses a hierarchy (root → rack → host → osd) to ensure replicas or EC chunks are placed on separate failure domains. See [Failure Domains and Topology](concepts/failure-domains-and-topology.md).

**Erasure Coding (EC)** — A data protection method that splits data into k data chunks and m parity chunks. More storage-efficient than replication but has higher CPU overhead. See [Erasure Coding Explained](concepts/erasure-coding-explained.md).

**Failure Domain** — A group of components that can fail together. Ceph uses failure domains (`osd`, `host`, `rack`, `zone`) to ensure data replicas are placed on separate physical boundaries. This project uses `failureDomain: host` for all pools. See [Failure Domains and Topology](concepts/failure-domains-and-topology.md).

**MON (Monitor)** — A Ceph daemon that maintains the cluster map and consensus. Requires a quorum (majority). See [Ceph and ODF](concepts/ceph-and-odf.md).

**ODF (OpenShift Data Foundation)** — Red Hat's storage solution for OpenShift, built on Ceph (via Rook). Provides block, file, and object storage. See [Ceph and ODF](concepts/ceph-and-odf.md).

**OOB (Out-of-Box)** — Resources created automatically by the ODF operator during installation. The OOB pools are `ocs-storagecluster-cephblockpool` (RBD) and `ocs-storagecluster-cephfilesystem-data0` (CephFS), each with `targetSizeRatio: 0.49`. OOB StorageClasses include `ocs-storagecluster-ceph-rbd`, `ocs-storagecluster-ceph-rbd-virtualization`, `ocs-storagecluster-ceph-rbd-encrypted`, and `ocs-storagecluster-cephfs`. See [CephBlockPool Setup](guides/ceph-pool-setup.md).

**OSD (Object Storage Daemon)** — The Ceph daemon responsible for storing data on a physical disk. Each NVMe drive in the cluster typically runs one OSD. Each OSD pod's CPU/memory request is set by the `resourceProfile` field on the StorageCluster (or overridden via `storageDeviceSets[].resources` — see **big-osd**). See [Ceph and ODF](concepts/ceph-and-odf.md).

**Rack (ROKS)** — A logical grouping in the CRUSH hierarchy. ROKS assigns worker nodes to 3 racks (`rack0`, `rack1`, `rack2`) in round-robin order. On a 3-node cluster, each rack has one node. Add nodes in multiples of 3 to maintain balanced rack distribution. See [Failure Domains and Topology](concepts/failure-domains-and-topology.md#roks-topology-how-racks-work).

**RADOS (Reliable Autonomic Distributed Object Store)** — The foundational layer of Ceph that provides distributed object storage. All higher-level Ceph interfaces (RBD, CephFS, RGW) are built on top of RADOS. See [Ceph and ODF](concepts/ceph-and-odf.md).

**RBD (RADOS Block Device)** — Ceph's block storage interface. Provides virtual block devices backed by RADOS objects. Used by ODF to fulfill PVCs. See [Ceph and ODF](concepts/ceph-and-odf.md).

**RBD Image** — A single virtual block device within an RBD pool. Each PVC backed by an ODF StorageClass is one RBD image. Images are thin-provisioned, support snapshots and clones, and their data is striped across RADOS objects distributed via PGs. Features like `exclusive-lock` and `object-map` are set per image at creation time via the StorageClass `imageFeatures` parameter.

**Rook** — A Kubernetes operator that automates Ceph deployment and management. ODF uses Rook internally. See [Ceph and ODF](concepts/ceph-and-odf.md).

**WAL (Write-Ahead Log)** — A sequential log used by databases to ensure durability. Writes are first recorded in the WAL before being applied to data pages. The `db-oltp` profile simulates WAL behavior with sequential 8k writes and `fsync=1`.

## ODF tuning terms

**balanced profile** — The default value for `StorageCluster.spec.resourceProfile`. Each OSD pod requests 2 vCPU / 5 GiB. Under VM workloads this exhausts OSD CPU: the guide reports that the cluster stops scaling at roughly 4 active VMs running mixed-70-30 I/O. See **performance profile** and [Step 2 in ODF Performance Best Practices](guides/odf-performance-best-practices.md).

**big-osd** — Test-suite name for the resource override that sets each OSD pod to 6 vCPU / 24 GiB through `StorageCluster.spec.storageDeviceSets[0].resources`. The documented `spec.resources.osd` path is silently ignored in ODF 4.20 and later. It is applied through `TUNE_CONFIGS[big-osd]` in `00-config.sh`. The extra cache memory is used only when `osd_memory_target=20G` is set too. It reserves 144 more vCPU across a 24-OSD cluster; on the reference cluster size, VM scheduling then fails above about 50 small VMs with `Insufficient CPU`. See [Step 3 in ODF Performance Best Practices](guides/odf-performance-best-practices.md).

**cephConfig** — Path under `StorageCluster.spec.managedResources.cephCluster.cephConfig` for runtime Ceph configuration overrides (for example `osd.osd_memory_target`, `osd.osd_mclock_profile`). The ocs-operator copies this map into the underlying CephCluster resource; Rook then writes the values into the Ceph config database. As of ODF 4.20, Rook can skip some keys (`osd_memory_target` was one), so the tune-sweep wrapper also pushes each value directly with `ceph config set`.

**mclock** — A Ceph OSD I/O scheduler that prioritises client I/O over background work (recovery, scrubs, backfill). The guide reports that setting `osd_mclock_profile: high_client_ops` lowered read tail latency by about 29% at a cost of about 4% peak throughput and slower recovery after a node loss. Combined with iothreads, throughput fell about 9% and both write and read tail latencies roughly doubled. See [Step 5 in ODF Performance Best Practices](guides/odf-performance-best-practices.md).

**osd_memory_target** — A Ceph OSD configuration key that controls how much memory each OSD's BlueStore cache uses. The Reef default is 4 GiB (`4294967296` bytes). On ROKS the cgroup-ratio auto-scaling that would normally raise it does not activate, so the value is set explicitly through `cephConfig.osd.osd_memory_target` or `ceph config set osd osd_memory_target`. The guide reports that raising it to 20 GiB on a 24-OSD cluster halved the worst 1% of operation times at 32 or more active VMs, with no CPU cost. See [Step 2b in ODF Performance Best Practices](guides/odf-performance-best-practices.md).

**performance profile** — The `performance` value for `StorageCluster.spec.resourceProfile`. It sets each OSD pod to 4 vCPU / 8 GiB, double the `balanced` default, and reserves 48 more vCPU across a 24-OSD cluster. The guide reports roughly double the peak IOPS, a halved latency cliff and 2 to 4 times more concurrent VMs before slowdown. See [Step 2 in ODF Performance Best Practices](guides/odf-performance-best-practices.md).

**resourceProfile** — A field on the StorageCluster custom resource that selects per-OSD CPU and memory sizing. Three values: `lean` (1 vCPU / 2 GiB), `balanced` (2 vCPU / 5 GiB, the default) and `performance` (4 vCPU / 8 GiB). The guide reports it as the largest single performance setting: moving from `balanced` to `performance` roughly doubled peak IOPS on rep3-virt. For denser workloads, the `storageDeviceSets[].resources` override (see **big-osd**) is applied on top of the chosen profile; there is no fourth profile. See [ODF Performance Best Practices](guides/odf-performance-best-practices.md).

**StorageCluster** — The top-level ODF custom resource (`ocs-storagecluster` in the `openshift-storage` namespace). Owns all ODF configuration: `resourceProfile`, `storageDeviceSets[].resources`, the `managedResources.cephCluster.cephConfig` overrides, and the set of StorageClasses installed. The ocs-operator reconciles this into the lower-level CephCluster CR, Rook configmaps, and downstream resources. The single object to patch when applying any of the tuning steps in this project's guide.

## IBM Cloud storage terms

**dp2 (defined performance, generation 2)** — The IBM Cloud VPC File Storage profile used by all File CSI StorageClasses in this project. Allows setting IOPS independently of share size (within range limits). Throughput = IOPS × 256 KB, capped at 8,192 Mbps. Max 96,000 IOPS (48,000 per single client). See [VSI Storage Testing Guide](guides/vsi-storage-testing-guide.md#ibm-cloud-file-csi-nfs).

**EIT (Encryption in Transit)** — IPsec encryption of NFS traffic between the worker node and the IBM Cloud File share mount target. Enabled via the `ibmc-vpc-file-eit` StorageClass (`isEITEnabled: "true"`). **Not supported on RHCOS worker nodes** — since ROKS uses RHCOS, EIT StorageClasses will fail to mount and are filtered out by the test suite. See [VSI Storage Testing Guide](guides/vsi-storage-testing-guide.md#ibm-cloud-file-csi-nfs).

**ENI / VNI (Virtual Network Interface)** — A dedicated network interface attached to an IBM Cloud File share mount target when `isENIEnabled: "true"` (default on all ROKS File CSI StorageClasses). Provides security-group-based access control and a dedicated network path to the share. Each PVC creates one VNI, consuming one IP address from the VPC subnet.

**File-on-filesystem indirection** — The extra abstraction layer when using filesystem-mode PVCs for VM disks. The guest VM thinks it's writing to a raw block device, but each I/O passes through QEMU's file I/O layer (operating on `disk.img`) and the host's filesystem or NFS stack before reaching the actual storage. Block-mode PVCs skip this layer entirely. See [How Storage Reaches the VM](concepts/openshift-virtualization.md#how-storage-reaches-the-vm).

**FileSharePool** — An IBM Cloud Pool CSI custom resource (`storage.ibmcloud.io/v1alpha1`) that pre-provisions a pool of NFS file shares for faster PVC binding. When present, `02-setup-file-storage.sh` auto-detects the CRD and creates a FileSharePool using settings from `00-config.sh`. The driver auto-creates a StorageClass with the same name. See [Configuration Reference](guides/configuration-reference.md#ibm-cloud-pool-csi).

**nconnect** — An NFS mount option (Linux kernel 5.3 and later) that creates several TCP connections per NFS mount point, so I/O runs over parallel connections. The IBM Cloud File CSI driver does not set it by default and IBM has not validated it. NFS has a 64 KB per-session I/O transfer limit, which several connections would spread across. The suite has not tested it.

**NFSv4.1** — The NFS protocol version required by IBM Cloud File Storage for VPC. The File CSI driver mounts shares with `hard,nfsvers=4.1,sec=sys` by default. NFSv4.1 supports O_DIRECT (client-side page cache bypass), delegations, and session-based semantics.

**Pool CSI** — See **FileSharePool**.

## Test suite terms

**Checkpoint** — A file (`results/<run-id>.checkpoint`) that records completed tests during a run. Each line contains a test key (`pool:vm_size:pvc_size:concurrency:profile:block_size`). Used by `--resume` to skip previously completed tests. See [Test Matrix Explained](architecture/test-matrix-explained.md#checkpoint--resume).

**Comparison Report** — An HTML dashboard generated by `./06-generate-report.sh --compare <run-id-1> <run-id-2>` that shows percentage deltas between two test runs. Uses direction-aware color coding (green = improvement, red = regression). See [Understanding Results](guides/understanding-results.md#comparison-reports).

**Concurrency** — In this project, the number of VMs running the same fio test simultaneously against the same storage pool. Tests contention and scalability. Default levels: 1, 5, 10.

**Dry-Run** — A mode (`--dry-run` flag) that calculates and prints the test matrix without creating any Kubernetes resources. Shows total permutations, resource requirements, and estimated runtime. See [Test Matrix Explained](architecture/test-matrix-explained.md#dry-run-mode).

**Extra StorageClasses (`--extra-sc`)** — A CLI flag on `04-run-tests.sh` and `run-all.sh` that includes pre-existing StorageClasses in the test matrix without requiring them to be managed by the setup scripts. Useful for testing custom or third-party StorageClasses. Can also be set via the `EXTRA_STORAGE_CLASSES` array in `00-config.sh`.

**Ranking Report** — An HTML report generated by `--rank` mode that compares all StorageClasses using 3 standardized tests per pool (random-rw/4k, sequential-rw/1M, mixed-70-30/4k). Includes a composite score (weighted: random IOPS 40%, sequential BW 30%, mixed IOPS 20%, p99 latency 10%), per-workload ranking tables with bar charts, and gold/silver/bronze highlighting. See [Running Tests — Ranking](guides/running-tests.md#storageclass-ranking).

**rep3-enc** — A test suite pool name that maps to the `ocs-storagecluster-ceph-rbd-encrypted` StorageClass. Uses the same OOB CephBlockPool as `rep3` but adds per-volume LUKS2 encryption via IBM Key Protect. Comparing `rep3` vs `rep3-enc` isolates the CPU overhead of encryption. See [Configuration Reference](guides/configuration-reference.md#the-three-rep3-variants) and [Encrypted Storage Setup](guides/encrypted-storage-setup.md).

**rep3-virt** — A test suite pool name that maps to the `ocs-storagecluster-ceph-rbd-virtualization` StorageClass. Uses the same OOB CephBlockPool as `rep3` but enables VM-optimized RBD image features (`exclusive-lock`, `object-map`, `fast-diff`, `krbd:rxbounce`). Comparing `rep3` vs `rep3-virt` isolates the impact of these features (the guides report up to 7x write IOPS). See [Configuration Reference](guides/configuration-reference.md#the-three-rep3-variants).

**Run ID** — A unique identifier for each test execution, formatted as `perf-YYYYMMDD-HHMMSS`. Used to label resources and organize results.

## fio and measurement terms

**Bandwidth (BW)** — The rate of data transfer, typically measured in KiB/s or MiB/s. Large-block sequential workloads are bandwidth-sensitive. See [fio Benchmarking](concepts/fio-benchmarking.md).

**Block Size (bs)** — The size of each I/O operation in fio. Small block sizes (4k) test IOPS; large block sizes (1M) test throughput. See [fio Benchmarking](concepts/fio-benchmarking.md).

**direct=1 (O_DIRECT)** — A fio flag that bypasses the OS page cache, sending I/O directly to the storage device. Required for accurate storage benchmarking. On NFSv4.1, O_DIRECT bypasses the client-side page cache but I/O still traverses the NFS protocol layer. See [fio Benchmarking](concepts/fio-benchmarking.md).

**fio (Flexible I/O Tester)** — An open-source tool for benchmarking and stress-testing I/O subsystems. The core measurement tool in this project. See [fio Benchmarking](concepts/fio-benchmarking.md).

**fsync** — A system call that forces data to be flushed from OS buffers to the underlying storage device. Critical for database workloads where durability matters. The `db-oltp` profile uses `fsync=1` for WAL writes.

**I/O Depth (iodepth)** — The number of I/O requests fio keeps in-flight simultaneously. Higher iodepth saturates the storage subsystem, revealing maximum throughput. Default: 32. See [fio Benchmarking](concepts/fio-benchmarking.md).

**IOPS (I/O Operations Per Second)** — A measure of how many read or write operations a storage system can handle per second. Small-block random workloads are IOPS-sensitive. See [fio Benchmarking](concepts/fio-benchmarking.md).

**Latency** — The time for a single I/O operation to complete. Measured as average (mean) and percentiles (p99 = 99th percentile). Reported in milliseconds in this project.

**libaio** — The Linux asynchronous I/O engine used by fio in this project. Allows multiple I/O operations to be submitted without waiting for each to complete, enabling high iodepth.

**numjobs** — The number of parallel fio worker processes. Each job runs the workload independently. Default: 4. Combined with iodepth, determines total I/O parallelism. Particularly important for NFS performance due to the 64 KB per-session I/O transfer limit.

**O_DIRECT** — A Linux open flag that bypasses the kernel page cache. See **direct=1**.

**p99 Latency** — The 99th percentile latency: 99% of operations complete within this time, 1% take longer. Captures the slow outliers that averages hide; critical for SLA evaluation. Also called "the worst 1% of operations" in plain-English contexts. See **Tail latency**.

**Ramp Time** — A warmup period before fio starts recording metrics. Allows caches and I/O queues to reach steady state. Default: 10 seconds.

**stonewall** — A fio directive that ensures the previous job completes before the next one starts. Prevents jobs from running in parallel within a single profile.

**Tail latency** — Latency at the slow end of the distribution (p95, p99, or worse). Captures slow outliers that the mean conceals. Often called "the worst 1% of operations" in plain-English contexts (referring to p99). The primary failure mode in storage systems under contention is tail-latency blowup, not mean-latency growth. See **p99 Latency**.

## Next steps

- [Kubernetes Basics](concepts/kubernetes-basics.md) — start with the platform terms
- [Ceph and ODF](concepts/ceph-and-odf.md) — the storage terms in context
- [fio Benchmarking](concepts/fio-benchmarking.md) — the measurement terms in context
- [ODF Performance Best Practices](guides/odf-performance-best-practices.md) — the tuning terms in context

## Where these come from

- [Kubernetes documentation](https://kubernetes.io/docs/concepts/storage/persistent-volumes/)
- [Ceph documentation](https://docs.ceph.com/en/latest/architecture/)
- [Red Hat OpenShift Data Foundation documentation](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation)
- [KubeVirt user guide](https://kubevirt.io/user-guide/)
- [fio documentation](https://fio.readthedocs.io/en/latest/fio_doc.html)
- [IBM Cloud Red Hat OpenShift documentation](https://cloud.ibm.com/docs/openshift)
- Test suite files: `00-config.sh`, `04-run-tests.sh`, `01-setup-storage-pools.sh`, `02-setup-file-storage.sh`
