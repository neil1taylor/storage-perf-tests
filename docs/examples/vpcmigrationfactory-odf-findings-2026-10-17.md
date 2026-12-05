# Compare ODF replica, EC and OSD sizing in IBM team notes

IBM team notes report ODF 4.21 results for replica and EC pools, OSD CPU sizing, a 303-VM scale test and worker settings. This suite did not reproduce them.

![ODF 4.21 pools compared in the team notes. 300 VMs per pool write to a 3-way replica pool and an erasure coded 4+2 pool. Both pools share 96 OSDs on 6 ODF storage nodes.](images/vpcmigrationfactory-odf-findings.drawio.svg)

[Download the editable diagram](images/vpcmigrationfactory-odf-findings.drawio.svg). Grey labels are the VMs and OSDs, which are the same for both pools. Bold labels are the pools the notes compare.

1. The 3-way replica pool with the virtualization StorageClass.
2. The erasure coded pool with 4 data and 2 parity chunks.

[Back to Documentation Index](../index.md)

The figures on this page come from the team notes, not from tests in this repository. Use them as leads. Each section names its source note.

## Terms used in this page

- **ODF (OpenShift Data Foundation)**: the Red Hat storage layer that runs Ceph in the cluster.
- **OSD (object storage daemon)**: the Ceph process that stores data on one drive.
- **Replica pool**: a Ceph pool that stores each object as full copies. A 3-way replica pool stores three copies.
- **EC (erasure coding)**: a protection method that stores data chunks plus parity chunks. EC 4+2 uses 4 data chunks and 2 parity chunks.
- **Failure domain**: the level at which Ceph keeps copies apart: host, rack or zone.
- **Flexible scaling**: an ODF setting that lets capacity grow one node at a time.
- **SZR and MZR**: single-zone and multi-zone ROKS clusters.
- **IO depth**: the number of I/O requests a fio job keeps in flight.
- **ROVE**: the name the team notes use for the OpenShift Virtualization on ROKS change checklist.

## EC and 3-way replica pools on ODF 4.21

The cluster had 6 ODF storage nodes of type `mx3d.metal.192x2048` and 96 OSDs. The OSDs had a CPU request of 2, a CPU limit of 4 and 24G of RAM. Both pools shared the same OSDs:

- 3-way replica: StorageClass `ocs-storagecluster-ceph-rbd-virtualization`.
- EC 4 data + 2 parity: StorageClass `odf-ec-block-k4p2`.

The test used 300 VMs per pool. Block sizes were 4k, 8k, 16k and 32k with IO depths of 4, 8, 16, 32 and 64, capped at 500 IOPS per VM and uncapped. Large blocks were 512k, 1m and 2m.

- With small blocks and high concurrency (300 VMs, IO depth 16 to 64), EC latency is high. The replica pool keeps read latency under 5 ms and write latency under 10 ms.
- At 150 VMs, EC meets the expected latency.
- With large blocks, EC gives better throughput.
- EC uses more OSD CPU for the same RAM.

Latency at 4k with the 500 IOPS cap:

| Pool | Read latency | Write latency |
|------|--------------|---------------|
| 3-way replica | 0.68 to 0.84 ms | 1.25 to 1.77 ms |
| EC 4+2 | 4.12 to 5.14 ms | 11.73 to 15.43 ms |

## OSD CPU sizing on ODF 4.20 and 4.21

ODF 4.20 uses rack-level replica placement. ODF 4.21 uses host-level replica placement with flexible scaling. The setup was a Gen2 ROKS cluster with 3 compute and 3 storage nodes of type `mx2d.metal.96x768`, OVN networking, MTU 1500 and ring buffer 1024. It ran 200 VMs (100G disk, 2 cores, 4G, several IO threads, StorageClass `openshift-virtualization-os-images`). The fio job was 4k randrw 70/30 with libaio and IO depth 64, capped at 100k IOPS in total.

| OSD size | 4.20 IOPS | 4.21 IOPS | Read latency 4.20 / 4.21 | Write latency 4.20 / 4.21 |
|----------|-----------|-----------|--------------------------|---------------------------|
| 4 vCPU / 8G | 56,925 | 70,021 | 219.8 / 175.3 ms | not recorded |
| 4 vCPU / 24G | 89,641 | 85,461 | 108.9 / 129.5 ms | not recorded |
| 8 vCPU / 24G | about 99 to 100k | about 99 to 100k | 1.83 / 2.36 ms | 5.17 / 5.98 ms |
| 8 vCPU / 32G | not recorded | not recorded | 2.31 / 2.08 ms | 6.31 / 5.35 ms |
| 8 vCPU / 64G | not recorded | not recorded | 0.95 / 1.02 ms | 2.53 / 2.57 ms |

The note concludes that OSD CPU is the main lever and that 4 vCPU OSDs saturate. [Tune ODF OSD resources on ROKS](odf-osd-resource-tuning-2026-06-04.md) measures the same lever in this suite.

## Scale test with 303 VMs

The cluster was a ROKS cluster `br-sao-1` on OCP 4.21.27 with 4 compute nodes and 6 ODF nodes. The StorageClass was `ocs-storagecluster-ceph-rbd-virtualization`.

- The VMs were 200 CentOS and 100 Windows at 2 vCPU and 4 GiB. The note gives 303 VMs in total. They were provisioned from a VolumeSnapshot source with no PVC clone, in 4 namespaces on localnet VLANs through a ClusterUserDefinedNetwork.
- All 303 VMs were running, none paused and all live-migratable. The VMs used 94.9 of 600 allocated vCPU (about 16 percent) and about 1,150 GiB of memory.
- fio ran on 50 CentOS VMs (randrw 70/30, 8K, IO depth 8). Per VM, read was about 1,774 IOPS at 1.58 ms mean and write was about 760 IOPS at 6.79 ms.

## Worker and ODF settings from the change checklist

The ROVE checklist lists these as workarounds for known issues.

| Area | Setting |
|------|---------|
| Workers | Set network ring buffer TX and RX to 4K |
| Workers | Set kubelet `nodeStatusMaxImages` (compute nodes only) |
| Workers | Optional: longer journalctl retention; PSI kernel parameters (needed by Kube Descheduler); QAT kernel parameters (needed by Intel Device Plugin) |
| ODF | Enable autoscale on `ocs-storagecluster-cephblockpool` |
| ODF | Remove the reclaimspace annotation from StorageClass `ocs-storagecluster-ceph-rbd-virtualization` |
| ODF | Size OSD and RBD NodePlugin pod CPU and RAM to the drive count and workload |
| ODF | If VMs deploy from snapshot-based PVCs, patch the snapshot RBD images to include the features `exclusive-lock` and `fast-diff` |
| ODF | Enable host-assisted copy (DR only). Host network is optional |

The reclaimspace annotation needs one of three actions. Nothing is needed on an install at 4.21.11 or later. An upgrade to 4.21.11 needs a patch of the StorageClass. An install at a version before 4.21.11 needs a new StorageClass to replace it.

The note lists the operators `node-healthcheck-operator` and `self-node-remediation`. It lists `cluster-kube-descheduler-operator` as broken and on hold.

## MZR and SZR ODF on ROKS VSI clusters

On the ODF add-on, SZR nodes get the labels `topology.rook.io/rack=rack0`, `rack1` and `rack2`.

| Install | SZR | MZR |
|---------|-----|-----|
| ODF add-on (`bx2.16x64`, remote storage) | failureDomain `rack` (automatic), flexibleScaling not set, replica 3 | failureDomain `zone` |
| ODF operator, DIY (`cx3d.16x40`, local storage) | failureDomain `host`, flexibleScaling `true` (automatic), storageDeviceSets replica 1 | failureDomain `zone`, flexibleScaling set manually, replica 3 |

[Compare ODF clusters across zone layouts](../odf-cluster-comparison.md) shows the same layouts measured in this suite.

## Next steps

- Read [Tune ODF OSD resources on ROKS](odf-osd-resource-tuning-2026-06-04.md) for the OSD CPU measurements made in this suite.
- Read [Compare ODF replication, resource profile and scale](odf-replication-scale-comparison.md) for the replica count measurements.

## Where these come from

- IBM team notes on ODF storage, scale and performance. The notes are internal and have no public URL. See `evidence/vpcmigrationfactory-odf-findings.md` for the note titles and dates.
- Ceph erasure coding: <https://docs.ceph.com/en/reef/rados/operations/erasure-code/>
