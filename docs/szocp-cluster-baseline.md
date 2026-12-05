# Read the szocp cluster baseline for ODF testing

The szocp cluster has 3 compact nodes and 24 NVMe OSDs. A pod-level fio test of rep3-virt reached 116 thousand random read IOPS at about 1 ms.

![The szocp compact cluster and the pod-level test. Three compact nodes host 24 OSDs, 8 per node, on the balanced profile. The OSDs hold the rep3-virt pool. A fio test pod mounts a 150 Gi RBD volume from the pool with krbd.](images/szocp-cluster-baseline.drawio.svg)

[Download the editable diagram](images/szocp-cluster-baseline.drawio.svg). Grey labels are the three nodes that host the OSDs. Bold labels are the parts this baseline measures.

1. What the baseline measures: the 24 OSDs that hold the data.
2. The pool the test volume is created in.
3. The pod that runs fio against the RBD volume.

[Back to Documentation Index](index.md)

The cluster is `szocp`, a self-managed OpenShift cluster. This page records its state before ODF performance tests, so that a result can be tied to the cluster configuration. [Compare ODF on multi-zone, single-zone and compact clusters](odf-cluster-comparison.md) compares it with the two ROKS clusters.

## Terms used in this page

- **Compact cluster**: a cluster whose 3 nodes run both the control plane and the workloads.
- **ODF (OpenShift Data Foundation)**: the Red Hat storage layer that runs Ceph in the cluster.
- **OSD (object storage daemon)**: the Ceph process that stores data on one drive.
- **Resource profile**: the ODF setting for OSD CPU and memory: Lean, Balanced or Performance.
- **Flexible scaling**: an ODF setting that lets capacity grow one node at a time.
- **CRUSH**: the Ceph algorithm and tree that decides where data copies go.
- **PG (placement group)**: a group of objects that Ceph places and replicates together.
- **krbd**: the Linux kernel RBD client that maps a Ceph volume as a block device on the node.
- **`rep3-virt`**: the 3-way replicated RBD pool with the virtualization-optimised StorageClass.
- **fio (Flexible I/O Tester)**: the open-source tool that generates the test I/O.
- **kubelet `volumesInUse`**: the list of volumes a node reports as attached.

## Cluster Infrastructure

| Property | Value |
|----------|-------|
| Platform | Self-managed OCP (compact: control-plane + worker) |
| OCP version | 4.20.17 |
| Region / Zone | eu-gb / eu-gb-1 (single-zone) |
| Nodes | 3 |
| Node role | control-plane, master, worker (combined) |
| CPU per node | 96 vCPU (Cascadelake-Server) |
| Memory per node | ~384 GiB (393,669 MiB allocatable) |
| VPC instance type | IBM Cloud VPC VSI (`ibm-cloud.kubernetes.io/vpc-instance-id` present) |
| OS | RHCOS 9.6 (kernel 5.14.0-570.99.1.el9_6) |
| Container runtime | CRI-O 1.33.10 |
| KubeVirt | Installed (cpu-model labels present) |

### Nodes

| Node | Internal IP | Status |
|------|-------------|--------|
| szocp-control-0-0.szocp.demosz.cloud | 10.68.1.4 | Ready |
| szocp-control-0-1.szocp.demosz.cloud | 10.68.1.6 | Ready |
| szocp-control-0-2.szocp.demosz.cloud | 10.68.1.5 | Ready |

---

## ODF / Ceph Configuration

| Property | Value |
|----------|-------|
| ODF version | 4.20.7-rhodf |
| Ceph version | Squid 19.2.1-331 |
| StorageCluster | `ocs-storagecluster` |
| Resource profile | **Balanced** (default — `resourceProfile` not set) |
| Flexible scaling | `true` |
| Failure domain | `host` (`kubernetes.io/hostname`) |
| Total OSDs | 24 (8 per node) |
| OSD device class | SSD |
| OSD backing storage | `localblock-sc` (local block devices) |
| OSD weight | 2.911 TiB each |
| Total raw capacity | ~70 TiB |
| Total used | 161 GiB (0.2%) |
| MONs | 3 (a, b, c) |
| MGRs | 2 (b active, a standby) |
| MDS | 2 (1 active, 1 hot standby) |
| RGW | 1 |

### ODF Resource Profiles

| Profile | OSD CPU request | OSD CPU limit | OSD Memory request | OSD Memory limit |
|---------|----------------|---------------|-------------------|-----------------|
| Lean | 1 | 1 | 2Gi | 2Gi |
| **Balanced** (current) | **1** | **2** | **5Gi** | **5Gi** |
| Performance | 4 | 4 | 8Gi | 8Gi |

Current per-node OSD resource consumption (8 OSDs):
- CPU requested: 8 cores out of 95.5 allocatable (8%)
- Memory requested: 40 GiB out of ~375 GiB allocatable (11%)

The cluster runs the `Balanced` profile, which matches a default customer deployment. The `Performance` profile is a later comparison point for the effect of more OSD CPU and memory.

---

## Node Resource Utilisation (at rest)

| Node | CPU used | CPU % | Memory used | Memory % |
|------|----------|-------|-------------|----------|
| control-0-0 | 2,314m | 2% | 19,745 MiB | 5% |
| control-0-1 | 2,521m | 2% | 50,184 MiB | 13% |
| control-0-2 | 3,431m | 3% | 50,731 MiB | 13% |

All nodes are lightly loaded. There is headroom for the `Performance` profile and for VM workloads.

---

## CRUSH Topology

```
root default (69.86 TiB)
├── host szocp-control-0-0 (23.29 TiB)
│   └── osd.0, osd.2, osd.7, osd.10, osd.12, osd.15, osd.18, osd.22  (all SSD, 2.91 TiB each)
├── host szocp-control-0-1 (23.29 TiB)
│   └── osd.3, osd.5, osd.8, osd.9, osd.13, osd.19, osd.20, osd.23
└── host szocp-control-0-2 (23.29 TiB)
    └── osd.1, osd.4, osd.6, osd.11, osd.14, osd.16, osd.17, osd.21
```

- CRUSH rule: `chooseleaf_firstn` by `host` on `default~ssd`
- Perfectly balanced: 8 OSDs per host, equal weight
- 3 failure domains (hosts) — supports rep2, rep3, and ec-2-1

---

## Ceph Pools

| Pool | Type | Size | PG count | target_size_ratio | Notes |
|------|------|------|----------|-------------------|-------|
| ocs-storagecluster-cephblockpool | replicated | 3 | 1024 | 0.49 | Main RBD pool |
| ocs-storagecluster-cephfilesystem-metadata | replicated | 3 | 16 | — | CephFS metadata |
| ocs-storagecluster-cephfilesystem-data0 | replicated | 3 | 512 | 0.49 | CephFS data |
| ocs-storagecluster-cephobjectstore.rgw.buckets.data | replicated | 3 | 256 | 0.49 | RGW data |
| .mgr | replicated | 3 | 1 | — | MGR |
| (7 other rgw pools) | replicated | 3 | 8 each | — | RGW metadata |

Total PGs: 1,865 across 12 pools, all `active+clean`.
PGs per OSD: ~78 average (1,865 PGs x 3 replicas / 24 OSDs gives about 233 PG instances per OSD, or about 78 per OSD per replica). The distribution is even.

---

## StorageClasses Available

| StorageClass | Provisioner | Notes |
|--------------|-------------|-------|
| ocs-storagecluster-ceph-rbd | openshift-storage.rbd.csi.ceph.com | Standard RBD |
| ocs-storagecluster-ceph-rbd-virtualization | openshift-storage.rbd.csi.ceph.com | VM-optimized (imageFeatures, rxbounce) |
| ocs-storagecluster-cephfs | openshift-storage.cephfs.csi.ceph.com | CephFS |
| ibmc-vpc-file-500-iops | vpc.file.csi.ibm.io | NFS dp2, 500 IOPS |
| ibmc-vpc-file-1000-iops | vpc.file.csi.ibm.io | NFS dp2, 1000 IOPS |
| ibmc-vpc-file-3000-iops | vpc.file.csi.ibm.io | NFS dp2, 3000 IOPS |
| localblock-sc | kubernetes.io/no-provisioner | OSD backing (local NVMe) |
| ocs-storagecluster-ceph-rgw | openshift-storage.ceph.rook.io/bucket | Object (bucket) |
| openshift-storage.noobaa.io | openshift-storage.noobaa.io/obc | Object (NooBaa) |

---

## Check the cluster before running tests

At the time of inspection the cluster reported:

```
HEALTH_WARN Slow OSD heartbeats on back (longest 9951ms); Slow OSD heartbeats on front (longest 9951ms)
  osd.5 to osd.9:  9951 ms (both on node szocp-control-0-1)
  osd.9 to osd.10: 2406 ms (node-1 to node-0)
```

The StorageCluster status was `Progressing`, not `Ready`, because the nodes had recently rebooted and the OSDs were 12 to 23 minutes old. Slow heartbeats cause latency spikes that invalidate test results. A test run needs the StorageCluster at `Ready` and no `HEALTH_WARN` for slow OSD heartbeats.

## Fix pods stuck in ContainerCreating after the File CSI install

Installing the IBM VPC File CSI driver (`vpc.file.csi.ibm.io`) restarted the nodes. The kubelets came back with stale `volumesInUse` entries: volumes listed as in use that had no VolumeAttachment. That blocked the attach and detach controller from processing any new volume mount in the cluster.

Symptoms:

- Pods with RBD PVCs stay in `ContainerCreating` or `Pending`.
- No VolumeAttachment objects are created and the kubelet logs no mount events.
- Four older VMs (vm-05, vm-15a, vm-19a, vm-20a) stayed in `Init:0/1`, which added to the stale state.

The cause is ghost entries in the kubelet `volumesInUse` list from volumes that were attached before the reboot. Restarting all 3 kubelets cleared the state and restored volume attachment:

```bash
oc debug node/<node-name> -- chroot /host systemctl restart kubelet
```

`<node-name>` is each of the three nodes in turn. The kube-controller-manager was also busy with a `storageclient-status-reporter` cron job and an `ocs-metrics-exporter` sync error loop (every-minute cron job plus constant conflict retries). That was not the root cause and may have delayed recovery. The `kubemacpool` webhook timed out, which blocked `virtctl stop`.

## Pod-level baseline (krbd, no QEMU)

The pod-level test runs fio directly in a pod with an RBD PVC. It measures raw Ceph with the kernel RBD client and no QEMU or virtio layer. The difference between these numbers and VM-level results is the cost of virtualisation.

Settings: pool `rep3-virt` (`ocs-storagecluster-ceph-rbd-virtualization`), runtime 60 s, ramp 10 s, iodepth 32, numjobs 4, size 4G and a 150Gi PVC.

| Test | Read IOPS | Read BW | Read latency | Write IOPS | Write BW | Write latency |
|------|-----------|---------|--------------|------------|----------|---------------|
| Random 4k | 116,196 | 454 MiB/s | 1.07 ms | 36,413 | 142 MiB/s | 3.45 ms |
| Sequential 1M | 10,127 | 10.1 GB/s | 12.56 ms | 3,594 | 3.6 GB/s | 35.23 ms |
| Mixed 70/30 4k | 47,185 | 184 MiB/s | 1.64 ms | 20,254 | 79 MiB/s | 2.37 ms |

- 116 thousand random read IOPS at about 1 ms is the single-client ceiling for 24 OSDs.
- The 10 GB/s sequential read fits saturation of the inter-node network.
- Write latency is about 3 times read latency, which matches the synchronous acknowledgement of 3 replicas.
- The mixed workload gives 67 thousand IOPS in total (47 thousand read and 20 thousand write).

## Reference: NFS and ODF on a different cluster

A different cluster (200 VMs, rate-limited, 70/30 random read/write) gave these results:

| Metric | NFS zonal (dp2) | ODF 3-replica | NFS regional (rfs) |
|--------|-----------------|---------------|---------------------|
| Latency at 100k IOPS | 0.90 ms | 4.90 ms | 55.79 ms |
| Latency at 200k IOPS | 1.34 ms | 22.80 ms | 79.13 ms |
| Latency standard deviation | 2.60 ms | 115.91 ms | 9.60 ms |

ODF latency rose about 5 times when the load doubled from 100k to 200k IOPS. NFS zonal rose about 1.5 times. The contributing factors are shared contention (200 VMs on a small number of OSDs against isolated NFS shares), 3 times the backend I/O from 3-replica writes, and OSD saturation at about 22 thousand IOPS per OSD, where Ceph software overhead (PG locking, replication acknowledgements) dominates. The szocp 24 OSDs spread 200k IOPS to about 8.3 thousand IOPS per OSD.

## Planned test sequence

The plan finds the maximum sustained IOPS and throughput of the 24-OSD cluster and locates the limit: NVMe, Ceph software, network or QEMU. The output is a latency against IOPS curve. Only the pod-level baseline is run; the rest of the sequence is planned.

Pre-requisites: the StorageCluster is `Ready`, there is no slow-heartbeat `HEALTH_WARN`, the OpenShift Virtualization operator is healthy, and the `performance` profile is an option for a later comparison.

| Order | Test | What it measures | Settings |
|---|---|---|---|
| 1 | Layer isolation | QEMU and virtio cost: the same fio in a pod (raw Ceph with krbd) and in a KubeVirt VM | One pod, one VM |
| 2 | Single VM ceiling | The knee of the latency curve | One VM, uncapped, `iodepth` 1, 4, 8, 16, 32, 64 and 128; randread, randwrite and randrw 70/30; bs 4k; `direct=1`; numjobs 1 |
| 3 | Replication impact | `rep2` against `rep3` write cost | Pools `rep2` and `rep3`, 1 VM, randwrite, bs 4k, `iodepth` 1, 4, 16 and 32 |
| 4 | Sequential throughput | Raw bandwidth | VMs 1 and then more; bs 1M; read and write; `iodepth` 16 to 32 |
| 5 | VM scaling curve | Where IOPS plateau and latency rises | VMs 1, 5, 10, 25, 50, 100, 150 and 200; uncapped; bs 4k, 128k and 1M; randrw 70/30 |
| 6 | PG count (optional) | The effect of PG count on a custom pool | `pgCount` 32, 64, 128 and 256 with the single VM settings |

The VM scaling curve takes the longest. The PG test applies if a bottleneck is suspected. The 24 NVMe OSDs are expected to deliver several GB/s of aggregate throughput.

## Next steps

- Read [Compare ODF on multi-zone, single-zone and compact clusters](odf-cluster-comparison.md) to compare szocp with the ROKS clusters.
- Read [Tune ODF OSD resources on ROKS](examples/odf-osd-resource-tuning-2026-06-04.md) for the resource-profile lever, which the plan lists for szocp as a later comparison.

## Where these come from

- Repository files: `results/perf-20260418-130100.log` (pod-level baseline). See `evidence/szocp-cluster-baseline.md`.
- [Ceph CRUSH maps](https://docs.ceph.com/en/reef/rados/operations/crush-map/)
- [Ceph placement groups](https://docs.ceph.com/en/reef/rados/operations/placement-groups/)
- [Kubernetes volume attachment](https://kubernetes.io/docs/concepts/storage/volumes/)
