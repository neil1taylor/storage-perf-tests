# Explain storage latency patterns across ROKS backends

See why Ceph RBD, CephFS, erasure coded pools and IBM Cloud File CSI differ in 4k random latency and how that affects the StorageClass you choose.

[Back to Documentation Index](../index.md)

This guide explains the latency patterns observed across storage backends in the ranking benchmarks. It covers why different backends behave the way they do, what the numbers mean for real workloads, and how to use this understanding when choosing a StorageClass.

The patterns described here are based on random 4k I/O (the `random-rw` profile with 4k block size), which is the most latency-sensitive workload and the standard benchmark for storage comparison.

The figures come from two ranking runs held in the suite: [27 February 2026](../examples/ranking-report-example.html), which covers every backend on this page, and [28 February 2026](../ranking-perf-20260228-164717.html), which covers the ODF pools. Each test used one VM (4 vCPU, 8 GiB) with a 150 GiB disk, a queue depth of 32, four fio jobs and a 60-second run. Where a range is given for an ODF pool, it spans both runs. Other clusters, sizes and VM counts give other figures.

## By the end of this guide you will

- Know the four latency profiles seen in the ranking runs.
- Know why volume mode and erasure coding change write latency.
- Know how a latency ranking can mislead.

![A test VM running 4k random fio reaches four backends: replicated Ceph RBD, CephFS, IBM Cloud File CSI and erasure coded Ceph RBD, each with its own average read and write latency.](images/latency-patterns.drawio.svg)

[Download the editable diagram](images/latency-patterns.drawio.svg). Bold labels are the four backends this guide compares; the grey label is the test VM.

1. Ceph RBD replicated: average reads about 1 ms, writes 6 to 9 ms.
2. CephFS: average reads about 1.5 ms, writes 14 to 21 ms.
3. IBM Cloud File CSI over NFS: average reads 21 to 128 ms, writes 22 to 130 ms.
4. Ceph RBD erasure coded: average reads about 1.5 ms, writes 10 to 12 ms.

## Terms used in this guide

- **RBD (RADOS block device)**: the Ceph block storage type that backs the ODF block StorageClasses.
- **Pool**: a Ceph logical group of data with one protection policy, either replication or erasure coding.
- **Erasure coding (EC)**: a protection method that splits data into chunks plus parity chunks, so it uses less raw space than replication.
- **StorageClass**: a Kubernetes object that says which storage backend and settings to use when a volume is requested.
- **PVC (PersistentVolumeClaim)**: a request for a volume. Kubernetes creates the volume from the StorageClass the claim names.
- **fio (Flexible I/O Tester)**: the open-source tool that generates the test I/O and reports IOPS, bandwidth and latency.
- **IOPS**: input/output operations per second, the count of reads and writes a storage system completes each second.

## The Big Picture

| Backend | Read average | Write average | Write p99 | Pattern |
|---|---|---|---|---|
| Ceph RBD replicated (Block PVC) | 1.0 to 1.2 ms | 6 to 9 ms | 97 to 194 ms | Fast reads, long write tail |
| CephFS | 1.2 to 1.5 ms | 14 to 21 ms | 434 to 751 ms | Longest write tail |
| Ceph RBD erasure coded (ec-2-1) | about 1.5 ms | 10 to 12 ms | 177 to 279 ms | Slower writes than replicated |
| IBM Cloud File CSI (NFS) | 21 to 128 ms | 22 to 130 ms | 27 to 175 ms | Reads and writes alike, set by the IOPS tier |

## Volume mode

The suite creates the data disk of a VM with `volumeMode: Block` on the Ceph RBD pools, and with `volumeMode: Filesystem` on CephFS, File CSI and Pool CSI.

With `volumeMode: Filesystem`, KubeVirt creates a `disk.img` file on the PVC, and each guest I/O passes through that file and its filesystem. With `volumeMode: Block`, QEMU uses the block device directly. Use `Block` for VM disks on RBD.

The two ranking runs contain no `Filesystem` test of the RBD pools, so they do not show how large the difference is.

## Ceph RBD replicated: fast reads, slower writes

| Pool (27 February run) | Read average | Write average | Read p99 | Write p99 |
|---|---|---|---|---|
| rep2 | 1.0 ms | 5.9 ms | 1.7 ms | 97 ms |
| rep3-virt | 1.2 ms | 6.6 ms | 1.9 ms | 104 ms |
| rep3 | 1.2 ms | 6.2 ms | 1.9 ms | 104 ms |
| rep3-enc | 1.2 ms | 6.2 ms | 1.9 ms | 106 ms |

### Why reads are fast

A read needs one OSD. The primary OSD for a placement group serves the read, often from its cache:

```
VM → QEMU → krbd → primary OSD → response
```

### Why writes are slower

The primary OSD replicates each write to the other OSDs and waits for them before the guest sees completion:

```
VM → QEMU → krbd → primary OSD → replicate to N-1 secondaries → acknowledgement
```

The kernel RBD client (krbd) has no write-back cache, so each write goes to the cluster.

### rep2 and rep3

rep2 keeps two copies instead of three. Its average write latency was lower than that of rep3 in both runs: 5.9 ms against 6.2 ms on 27 February, and 7.1 ms against 8.6 ms on 28 February. Average read latency differs by 0.1 ms.

## rep3-virt and rep3 measure about the same

The `rep3-virt` pool uses the ODF virtualization StorageClass, which sets the `exclusive-lock`, `object-map` and `fast-diff` image features and the `rxbounce` map option. The `rep3` pool uses the default ODF block StorageClass.

| Measure (27 February run) | rep2 | rep3 | rep3-virt |
|---|---|---|---|
| Random 4k IOPS | 71,966 | 64,504 | 64,483 |
| Mixed 70/30 4k IOPS | 53,574 | 49,203 | 48,641 |
| Sequential 1M throughput (MiB/s) | 8,306 | 7,616 | 7,599 |

`rep2` is ahead on random IOPS and throughput. `rep3-virt` and `rep3` differ by about 1% or less. The 28 February run has no random IOPS or latency figure for `rep3-virt`.

### Practical choice

Use the virtualization StorageClass with `volumeMode: Block` for VM disks that need three copies. Choose it for the `rxbounce` option, which prevents CRC errors in some guest operating systems, not for a speed gain.

## CephFS pools: file indirection and a long write tail

CephFS pools (`cephfs-rep3`, `cephfs-rep2`) cannot use `volumeMode: Block`, because CephFS is a filesystem, not a block device. KubeVirt creates a `disk.img` file on the CephFS mount:

1. Each guest I/O passes through the QEMU file layer and the CephFS POSIX stack before it reaches Ceph.
2. File operations such as open and create go through the metadata servers (MDS), which RBD does not have.

In both runs, CephFS had the highest average write latency of the ODF pools and by far the highest write p99. Use RBD for VM disks unless you need a shared POSIX filesystem.

## IBM Cloud File CSI: set by the IOPS tier

File CSI shows reads and writes of about equal latency:

| StorageClass (27 February run) | Read average | Write average | Read p99 | Write p99 |
|---|---|---|---|---|
| ibmc-vpc-file-3000-iops | 21 ms | 22 ms | 27 ms | 27 ms |
| ibmc-vpc-file-1000-iops | 64 ms | 65 ms | 81 ms | 76 ms |
| ibmc-vpc-file-500-iops | 128 ms | 130 ms | 181 ms | 175 ms |

### Why reads and writes are alike

Every I/O, read or write, travels the same path:

```
VM → NFS client → network → IBM Cloud file share → response
```

No local replica shortens the path for reads.

### Why latency follows the tier

With a queue depth of 32 and four jobs, 128 I/Os are in flight. The file share limits the rate to its tier, so each I/O waits longer on a lower tier. Total random 4k IOPS were 5,839 on the 3000-IOPS class, 1,984 on the 1000-IOPS class and 989 on the 500-IOPS class.

### Low jitter

The p99 latency was 1.2 to 1.4 times the average. On replicated RBD the write p99 was more than ten times the write average. File CSI is therefore more predictable, at a higher average latency.

## Erasure coded pools: slower writes

| Pool (27 February run) | Read average | Write average | Read p99 | Write p99 |
|---|---|---|---|---|
| ec-2-1 | 1.5 ms | 10 ms | 2.6 ms | 177 ms |

Average write latency was about 1.7 times that of `rep2` in both runs. Read latency was close to that of the replicated pools.

### Why reads cost a little more

For ec-2-1 (two data chunks, one coding chunk), a read collects the data chunks from more than one OSD:

```
VM → krbd → replicated metadata pool → erasure coded data pool → response
```

### Why writes cost more

An erasure coded write must:

1. Split the data into k data chunks and calculate m coding chunks.
2. Write the image metadata to a replicated pool.
3. Write all k+m chunks to k+m OSDs.
4. Wait for all of them.

### When erasure coding still makes sense

Erasure coding trades latency for storage efficiency. ec-2-1 uses 1.5 times the data size in raw capacity, against 2 times for rep2 and 3 times for rep3. Consider it for read-heavy data, or where capacity is the limit. Test sequential throughput first: on 27 February ec-2-1 reached 5,814 MiB/s against 7,616 MiB/s for rep3, and on 28 February 4,214 MiB/s against 7,966 MiB/s.

## How the latency ranking can mislead

The ranking report sorts by **average p99 = (read p99 + write p99) / 2**. In the 27 February run the first three places were:

| Rank | Pool | Read p99 | Write p99 | Average p99 |
|---|---|---|---|---|
| 1 | ibmc-vpc-file-3000-iops | 27 ms | 27 ms | 27 ms |
| 2 | bench-pool (Pool CSI) | 2 ms | 62 ms | 32 ms |
| 3 | rep2 | 2 ms | 97 ms | 49 ms |

File CSI ranks first although its reads are more than ten times slower than those of `rep2`, because its short write tail keeps the average low.

### Choose the right measure for your workload

| Workload | Look at | Why |
|----------|---------|-----|
| Read-heavy database | Read average, read p99 | Reads dominate |
| Write-heavy logging or events | Write average, write p99 | The ingestion rate matters most |
| Mixed OLTP | Both, weighted by the read and write ratio | A 70/30 workload is mostly reads |
| Service with a latency SLA | The higher of read p99 and write p99 | An SLA does not separate reads and writes |
| Throughput pipeline | Sequential throughput | Latency matters less for bulk I/O |

## IBM Cloud Pool CSI: pre-provisioned NFS

Pool CSI (`bench-pool`) serves volumes from a file share pool that is provisioned in advance, by default with 40,000 IOPS. Its latency is not that of a File CSI tier: in the 27 February run it measured 1.7 ms average read, 4.3 ms average write and 62 ms write p99, with 53,506 random 4k IOPS.

A PVC binds quickly from the pool, because no new file share has to be created.

## Summary

1. Use `volumeMode: Block` for VM disks on Ceph RBD.
2. Replicated Ceph RBD reads average about 1 ms and writes 6 to 9 ms. The write p99 is 97 to 194 ms.
3. `rep2` was ahead of `rep3` and `rep3-virt` on random IOPS. `rep3-virt` and `rep3` measured about the same.
4. File CSI reads and writes have about equal latency, set by the IOPS tier.
5. CephFS had the longest write tail, 434 to 751 ms at p99.
6. Erasure coded writes averaged about 1.7 times those of `rep2`.

## Next steps

- [Understanding Results](understanding-results.md) — How to read all report formats and analysis tips
- [fio Profiles Reference](../architecture/fio-profiles-reference.md) — What each benchmark profile measures
- [CephBlockPool Setup](ceph-pool-setup.md) — Image features, VM-optimized settings, and performance impact
- [Configuration Reference](configuration-reference.md) — The three rep3 variants and their differences

## Where these come from

- Ceph pools: [https://docs.ceph.com/en/latest/rados/operations/pools/](https://docs.ceph.com/en/latest/rados/operations/pools/)
- fio documentation: [https://fio.readthedocs.io/en/latest/fio_doc.html](https://fio.readthedocs.io/en/latest/fio_doc.html)
- KubeVirt user guide: [https://kubevirt.io/user-guide/](https://kubevirt.io/user-guide/)
- The latency, IOPS and throughput figures: [ranking run of 27 February 2026](../examples/ranking-report-example.html) and [ranking run of 28 February 2026](../ranking-perf-20260228-164717.html)
