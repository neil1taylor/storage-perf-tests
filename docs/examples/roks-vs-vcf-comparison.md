# Compare ROKS and VMware VCF storage performance for VMs

ROKS with ODF block storage delivered more sequential and mixed IOPS than VMware VCF on vSAN ESA. VCF delivered more random read IOPS and more NFS IOPS per GB.

![Storage targets compared on ROKS and VMware VCF. On the ROKS cluster, a test VM reaches ODF block pools and IBM Cloud File CSI NFS tiers. On the VCF cluster, a test VM reaches vSAN ESA policies and NFS Endurance shares.](images/roks-vs-vcf-comparison.drawio.svg)

[Download the editable diagram](images/roks-vs-vcf-comparison.drawio.svg). Grey labels are the test VMs. Bold labels are the storage targets this page compares.

1. ODF block pools on the ROKS cluster: `rep3-virt`, `rep2` and `ec-2-1`.
2. IBM Cloud File CSI NFS tiers on the ROKS cluster: 500, 1000 and 3000 IOPS.
3. vSAN ESA policies on the VCF cluster: `raid1-ftt1` and `raid5-ftt1`.
4. NFS Endurance shares on the VCF cluster: 2 and 4 IOPS per GB.

[Back to Documentation Index](../index.md)

## Terms used in this page

- **ROKS (Red Hat OpenShift on IBM Cloud)**: the managed OpenShift service on IBM Cloud. Here it runs virtual machines with OpenShift Virtualization.
- **VCF (VMware Cloud Foundation)**: the VMware software bundle that includes vSphere and vSAN.
- **ODF (OpenShift Data Foundation)**: the Red Hat storage layer that runs Ceph inside the cluster.
- **Ceph RBD (RADOS block device)**: the Ceph block storage type behind the ODF block pools.
- **vSAN ESA (Express Storage Architecture)**: the VMware software-defined storage that pools local NVMe drives on the ESXi hosts.
- **FTT (failures to tolerate)**: the number of host failures a vSAN policy survives. `raid1-ftt1` mirrors data. `raid5-ftt1` stores data as 3 data parts plus 1 parity part.
- **Erasure coding (EC)**: a protection method that stores data chunks plus parity chunks. `ec-2-1` uses 2 data chunks and 1 parity chunk.
- **NFS Endurance share**: a VMware-side NFS share whose IOPS scale with its size at a fixed number of IOPS per GB.
- **fio (Flexible I/O Tester)**: the open-source tool that generates the test I/O and reports IOPS, bandwidth and latency.
- **IOPS**: input/output operations per second.
- **p99 latency**: the latency that 99 percent of operations beat. It shows the slow tail.
- **SLA**: the write p99 limit used in the scale test. Here it is 5 ms.

## Test conditions

Both platforms ran the same parameters:

| Parameter | ROKS | VCF |
|-----------|------|-----|
| VM size | medium (4 vCPU, 8 GiB) | medium (4 vCPU, 8 GiB) |
| Disk size | 150 GiB | 150 GiB |
| fio runtime | 60 s (10 s ramp) | 60 s |
| I/O depth | 32 | 32 |
| fio workers | 4 | 4 |
| Direct I/O | Yes (O_DIRECT) | Yes (O_DIRECT) |
| fio file size | 4 GiB | 4 GiB |
| Concurrency | 1 VM (uncapped IOPS) | 1 VM (uncapped IOPS) |
| Test file prefill | Yes (sequential 4M write before measurement) | Not applicable: file allocation behaves differently on vSAN |

Absolute values are directly comparable across the two platforms.

The ROKS block pools use `volumeMode: Block` PVCs. This gives QEMU direct block device passthrough (`host_device` with `aio=native`) and removes the `disk.img` file layer. The file layer caused a 48 times write penalty with `volumeMode: Filesystem`.

The ROKS numbers come from a fio runner that prefills the test file and reads and writes the file `fio-testfile`. Without the prefill, the 4 MiB RBD objects are allocated during the measurement window. That allocation inflated ROKS write p99 to 50 to 354 ms and let random reads from unallocated regions return zeros without reaching the OSDs. With the prefill, ROKS write p99 on replicated pools is 5 to 33 ms depending on the workload. [Compare ODF replication, resource profile and scale](odf-replication-scale-comparison.md) explains the cause in full.

## Storage mapping

Each ROKS storage type is paired with the closest VCF storage type by architecture and intended use. This is an approximate mapping for orientation.

| Category | ROKS | VCF | Basis for the pairing |
|----------|------|-----|-----------|
| Best replicated | `rep3-virt` (3-way RBD, VM-optimized, Block) | `raid1-ftt1-thick` (RAID-1 thick) | Top replicated performer on each platform |
| Standard replicated | `rep2` (2-way RBD, Block) | `raid1-ftt1` (RAID-1 thin) | Default replicated tier |
| CephFS | `cephfs-rep3` (3-replica CephFS, Filesystem) | `raid1-ftt1` (RAID-1 thin) | POSIX filesystem against thin replicated; both use filesystem indirection |
| Erasure coded | `ec-2-1` (2+1 EC) | `raid5-ftt1` (RAID-5 3+1) | Parity-based space-efficient storage |
| NFS mid tier | `ibmc-vpc-file-1000-iops` | `workload-share-3hq5c` (4 IOPS/GB) | Mid-range NFS |
| NFS low tier | `ibmc-vpc-file-500-iops` | `workload-share-x1ydq` (2 IOPS/GB) | Low-end NFS |
| NFS mid-high tier | `ibmc-vpc-file-3000-iops` | No direct equivalent | Higher-tier File CSI |

The CephFS row uses `cephfs-rep3`, a 3-replica CephFS pool. A 2-replica pool, `cephfs-rep2`, was the original pairing. On the measured cluster its PVCs do not bind because of a CephFS CSI authentication-capabilities error that is not a performance issue. The extra replica adds modest write overhead. Reads and throughput are comparable.

The IBM Cloud Pool CSI tier is not in the tables because the Pool CSI driver is not installed on the measured cluster.

## Random 4k read IOPS

The `random-rw.fio` profile runs the `[rand-read]` job and then the `[rand-write]` job (`stonewall`). This table shows the read job only.

| Category | ROKS (rep) | VCF | Delta |
|----------|-----------:|----:|------:|
| Best replicated | 52,170 | 81,578 | -36.1% |
| Standard replicated | 61,490 | 80,851 | -23.9% |
| CephFS | 53,586 | 80,851 | -33.7% |
| Erasure coded | 44,862 | 69,361 | -35.3% |
| NFS mid-high tier | 2,997 | n/a | n/a |
| NFS mid tier | 997 | 14,745 | -93.2% |
| NFS low tier | 497 | 7,671 | -93.5% |

## Random 4k write IOPS

This table shows the write job from the same `random-rw.fio` run. The VCF run has no separate write figure.

| Category | ROKS | VCF | Delta |
|----------|-----:|----:|------:|
| Best replicated (`rep3-virt`) | 35,435 | Not in source run | n/a |
| Standard replicated (`rep2`) | 43,326 | Not in source run | n/a |
| CephFS (`cephfs-rep3`) | 29,139 | Not in source run | n/a |
| Erasure coded (`ec-2-1`) | 13,132 | Not in source run | n/a |
| NFS mid-high tier | 2,997 | n/a | n/a |
| NFS mid tier | 997 | Not in source run | n/a |
| NFS low tier | 497 | Not in source run | n/a |

Replica count matters most for writes. `rep2` writes are about 22 percent faster than `rep3-virt` writes.

## Sequential 1M throughput

The `sequential-rw.fio` profile runs the read job and then the write job (`stonewall`). Values are MiB/s.

| Category | ROKS read | VCF read | Delta | ROKS write | VCF write |
|----------|----------:|---------:|------:|-----------:|----------:|
| Best replicated | 6,338 | 1,229.6 | +415.4% | 2,926 | n/a |
| Standard replicated | 5,737 | 1,223.0 | +369.0% | 2,871 | n/a |
| CephFS | 4,980 | 1,223.0 | +307.2% | 1,297 | n/a |
| Erasure coded | 3,668 | 1,688.3 | +117.2% | 2,794 | n/a |
| NFS mid-high tier | 188 | n/a | n/a | 188 | n/a |
| NFS mid tier | 64 | 999.0 | -93.6% | 63 | n/a |
| NFS low tier | 31 | 502.4 | -93.8% | 31 | n/a |

ROKS delivers 4 to 5 times the VCF sequential read throughput on replicated block storage. The prefill removes zero-region reads, so the read figures reflect data read from the OSDs.

## Mixed 70/30 4k

The `mixed-70-30.fio` profile is one `randrw` job without `stonewall`. Reads and writes share the same measurement window.

| Category | ROKS read IOPS | ROKS write IOPS | ROKS total | VCF total | Delta (total) |
|----------|---------------:|----------------:|-----------:|----------:|--------------:|
| Best replicated | 34,314 | 14,740 | 49,054 | 22,515 | +117.9% |
| Standard replicated | 37,796 | 16,231 | 54,027 | 23,397 | +130.9% |
| CephFS | 27,654 | 11,879 | 39,533 | 23,397 | +69.0% |
| Erasure coded | 19,419 | 8,356 | 27,775 | 23,049 | +20.5% |
| NFS mid-high tier | 2,096 | 901 | 2,997 | n/a | n/a |
| NFS mid tier | 697 | 300 | 997 | 8,181 | -87.8% |
| NFS low tier | 345 | 151 | 496 | 4,086 | -87.9% |

ROKS leads on every block-storage tier. On the NFS mid and low tiers the provisioned IOPS cap limits ROKS.

## Capacity ceiling in the scale test

The ranking tables show the speed of one VM on each tier. The scale test shows how many VMs each tier carries before write p99 passes the SLA. Both runs use `mixed-70-30-rated.fio` (70/30 read/write, 4k, queue depth 32) with the prefill and a wall-clock start barrier. Each VM offers 500 IOPS and the write p99 SLA is 5 ms.

| Source | Pool | Capacity (VMs) | Aggregate IOPS at capacity | Write p99 at capacity | Breach (VMs) | Write p99 at breach |
|--------|------|---------------:|--------------------------:|---------------------:|-------------:|-------------------:|
| ROKS | `rep3-virt` (3-way RBD) | 16 | 15,968 | 2.51 ms | 20 | 38.01 ms |
| ROKS | `rep2` (2-way RBD) | 20 | 19,960 | 2.04 ms | 24 | 175.11 ms |
| VCF | `raid5-ftt1` (vSAN ESA RAID-5, FTT=1) | **21** | **20,958** | 4.29 ms | 26 | 36.96 ms |

At the 5 ms SLA, vSAN `raid5-ftt1` carries one more VM than the ROKS `rep2` pool and five more than `rep3-virt`. ROKS synchronous replication has a latency floor of about 2 ms on `rep2` even at idle. That leaves a narrow band before the saturation cliff. Both ROKS pools degrade sharply after the breach: `rep2` write p99 rises from 2 ms to 175 ms at the next step. vSAN rises from 4 ms to 37 ms.

Three limits apply to these figures:

- The 500 IOPS per VM cap is lower than the per-VM IOPS ceiling of ODF on this hardware. At higher offered loads the aggregate IOPS advantage of many parallel OSDs changes the result. The ranking tables show the uncapped single-VM peaks.
- The ROKS ceilings here (16 and 20 VMs) are lower than the ceilings in [Compare ODF replication, resource profile and scale](odf-replication-scale-comparison.md) (32 and 40 VMs). Both sets come from the same cluster: three `bx2d.metal.96x384` workers with 24 NVMe OSDs, the `mixed-70-30-rated` profile at 500 IOPS per VM and a 5 ms write p99 SLA. The 32 and 40 VM ceilings are at the `balanced` ODF resource profile. The ODF resource profile of the 16 and 20 VM runs is not recorded, and the OSDs had been restarted since the earlier runs. The two sets came from different runs and are not comparable.
- vSAN `raid5-ftt1` stays at 2 to 4 ms write p99 from 1 to 21 VMs and then rises to 37 ms at 26 VMs and 200 ms at 32 VMs. ROKS `rep2` shows the same shape with a narrower passing band.

An interactive chart with the per-step tables is the file [scale-test-roks-vs-vcf-raid5-ftt1.html](scale-test-roks-vs-vcf-raid5-ftt1.html). Download it from this page. The VMware input files are `ramp.csv` and `ramp-summary.json` of the `raid5-ftt1` scale test; the `--roks` and `--vsan-ref` options of `06-generate-report.sh --compare-scale` read them.

## Write p99 latency

Lower is better. Values are milliseconds.

| Category | random-write p99 | sequential-write p99* | mixed-70-30 write p99 | VCF average p99 |
|----------|-----------------:|---------------------:|----------------------:|----------------------:|
| Best replicated (`rep3-virt`) | 28.70 | not latency-bound | 5.60 | 10.25 |
| Standard replicated (`rep2`) | 15.27 | not latency-bound | 4.95 | 10.25 |
| CephFS (`cephfs-rep3`) | 12.52 | not latency-bound | 8.36 | 10.25 |
| Erasure coded (`ec-2-1`) | 89.65 | not latency-bound | 49.02 | 13.33 |
| NFS mid-high tier | 51.64 | not latency-bound | 52.69 | n/a |
| NFS mid tier | 139.46 | not latency-bound | 149.95 | 18.45 |
| NFS low tier | 341.84 | not latency-bound | 329.25 | 20.87 |

\* The sequential 1M test is bandwidth-bound. Its p99 is the time of one 1 MiB operation, which scales with block size and does not compare with small-block latency. The VCF average p99 column comes from the earlier VCF run, which was measured with the VCF numbers in the other tables.

- For mixed VM workloads, ROKS `rep2` and `rep3-virt` reach 5 to 6 ms write p99, against 10 ms on VCF.
- For pure random small-block writes, ROKS replicated pools reach 15 to 29 ms against about 10 ms on VCF. This is the one pattern where the vSAN local commit path beats the Ceph synchronous replicated commit path.
- `ec-2-1` has a latency cost of 49 to 90 ms write p99. Erasure coding encodes on every write.

## Findings

1. **ROKS leads on sequential throughput.** It delivers 3 to 5 times the VCF bandwidth on replicated block storage, because Ceph streams data across many OSDs in parallel.
2. **ROKS leads on mixed workloads.** With 70/30 4k I/O it delivers 1.2 to 2.3 times the VCF IOPS on block storage, at 5 to 8 ms write p99 on the replicated pools.
3. **VCF leads on pure random IOPS on block storage.** VCF leads by 24 to 36 percent on the read half of `random-rw`. The VCF RAID-1 stripe across local SSDs has a shorter read path than Ceph reads across OSDs.
4. **Tail latency on replicated pools is competitive.** `rep2` mixed write p99 is 4.95 ms against 10.25 ms on VCF. VCF leads on pure random writes by about 5 to 18 ms.
5. **CephFS has strong throughput and a modest random IOPS gap.** `cephfs-rep3` delivered 4 times the sequential throughput of VCF RAID-1 thin and 1.7 times the mixed IOPS. Random IOPS were 34 percent lower and mixed write p99 was 12 ms against 10 ms on VCF.
6. **Erasure coding is competitive on throughput and slower on random I/O and latency.** `ec-2-1` delivered 21 percent more mixed IOPS and 117 percent more read throughput than VCF RAID-5. VCF led random IOPS by 35 percent and latency by about 7 times.
7. **VCF NFS Endurance leads on the NFS mid and low tiers.** The IBM Cloud File CSI 500 and 1000 IOPS tiers are capped by provisioned IOPS and do not scale with capacity. VCF Endurance shares at 2 to 4 IOPS per GB scale with disk size and deliver 7 to 8 times the IOPS and throughput.

### Scorecard

| Category | Random read IOPS | Random write IOPS | Sequential throughput | Mixed total IOPS | Mixed write p99 |
|----------|------------------|-------------------|----------------------|------------------|-----------------|
| Best replicated | VCF | No VCF write figure | **ROKS** | **ROKS** | **ROKS** |
| Standard replicated | VCF | No VCF write figure | **ROKS** | **ROKS** | **ROKS** |
| CephFS | VCF | No VCF write figure | **ROKS** | **ROKS** | **ROKS** |
| Erasure coded | VCF | No VCF write figure | **ROKS** | **ROKS** | VCF |
| NFS mid tier | VCF | n/a | VCF | VCF | VCF |
| NFS low tier | VCF | n/a | VCF | VCF | VCF |

For block-storage VM workloads, ROKS wins or ties on throughput, mixed IOPS and mixed-workload tail latency. VCF wins pure random IOPS by 24 to 36 percent and pure random write latency on replicated pools. Mixed read/write I/O with varying block sizes and sustained throughput matches ROKS. Pure random small-block workloads match VCF. On the NFS tiers, VCF Endurance IOPS per GB beat the flat IOPS provisioning of IBM Cloud File CSI at the mid and low tiers.

## Next steps

- Read [Compare ODF replication, resource profile and scale](odf-replication-scale-comparison.md) for the pool-by-pool ramp data behind the ROKS numbers.
- Read [Tune ODF OSD resources on ROKS](odf-osd-resource-tuning-2026-06-04.md) to see how OSD CPU and memory change the ROKS ceilings.

## Where these come from

- Run output kept by the author and not published here: `reports/results-perf-20260526-214036.csv` (ROKS ranking), `results/scale-test/` and `reports/scale-test-*.html` (ROKS scale test), `vsan-reference/raid5-ftt1/` (VCF scale test; the example scale-test report is `scale-test-roks-vs-vcf-raid5-ftt1.html` in this folder).
- fio: <https://fio.readthedocs.io/en/latest/fio_doc.html>
- Ceph erasure coding: <https://docs.ceph.com/en/reef/rados/operations/erasure-code/>
- Ceph block devices (RBD): <https://docs.ceph.com/en/reef/rbd/>
- IBM Cloud File Storage for VPC profiles: <https://cloud.ibm.com/docs/vpc?topic=vpc-file-storage-profiles>
