# Compare ODF replication, resource profile and scale on ROKS

On a 3-worker ROKS cluster, IBM Cloud File CSI carried the most VMs at 500 IOPS each. ODF delivered 14 to 34 times the IOPS for a single uncapped VM.

![Storage backends measured on one ROKS cluster. Test VMs write to Ceph RBD pools rep1, rep2, rep3 and rep3-virt on 24 NVMe OSDs, and to IBM Cloud File CSI shares. The OSDs run at the balanced or the performance resource profile.](images/odf-replication-scale-comparison.drawio.svg)

[Download the editable diagram](images/odf-replication-scale-comparison.drawio.svg). The grey label is the test VMs. Bold labels are the backends and settings this page compares.

1. Ceph RBD pools with one, two or three replicas.
2. The 24 OSDs on NVMe drives, at the `balanced` or `performance` resource profile.
3. IBM Cloud File CSI shares on the 3000 IOPS profile, one per VM.

[Back to Documentation Index](../index.md)

The cluster is a ROKS cluster of 3 `bx2d.metal.96x384` bare metal workers with NVMe-backed ODF and OpenShift Virtualization 4.20. Both tests ran with the prefill and the synchronized fio start described under "Method fix".

## Terms used in this page

- **ODF (OpenShift Data Foundation)**: the Red Hat storage layer that runs Ceph in the cluster.
- **OSD (object storage daemon)**: the Ceph process that stores data on one drive.
- **Replica count**: the number of full copies of each object. `rep3` stores three, `rep2` two and `rep1` one.
- **`rep3-virt`**: the 3-way replicated RBD pool with the virtualization-optimised StorageClass.
- **Resource profile**: the ODF setting for OSD CPU and memory. `balanced` is 2 vCPU and 5 GiB per OSD. `performance` is 4 vCPU and 8 GiB.
- **IBM Cloud File CSI**: the driver that provisions IBM Cloud NFS file shares. Each share has a provisioned IOPS cap.
- **Scale test (`--scale-test`)**: a run that adds VMs step by step, each at a fixed IOPS cap, until write p99 passes the SLA.
- **Ranking (`--rank`)**: a run of one VM driving each pool uncapped.
- **SLA**: the write p99 limit of the scale test. Here it is 5 ms.
- **p50, p95, p99 latency**: the latency that 50, 95 and 99 percent of operations beat.
- **Prefill**: a sequential write of the whole fio test file before measurement, which allocates every RBD object.
- **PG autoscaler**: the Ceph function that sets the placement group count of each pool.

## Summary

Two tests ran on the same cluster. They answer different questions and the winner changes with the question.

- **How many VMs at moderate intensity?** (scale test, 500 IOPS per VM, 5 ms write p99 SLA): IBM Cloud File CSI wins on VM density and per-operation latency.
- **How fast can one heavy VM go?** (ranking, uncapped, one VM): ODF wins by 14 to 34 times on throughput and per-operation latency.

Each File CSI share has a hard IOPS cap (3,000 IOPS at the 3000 IOPS profile). File CSI replicates off-host and asynchronously, which gives low per-operation latency and low single-VM throughput. ODF lets one client drive many OSDs at once, which gives high single-VM throughput. ODF pays a synchronous replication cost that hurts under multi-VM contention.

## Scale-test results: VM density at 500 IOPS per VM

The SLA is 5 ms write p99.

The workload is `mixed-70-30-rated.fio`.

| Storage backend | VMs sustained | Total IOPS | Write p99 | Notes |
|-----------------|--------------:|-----------:|----------:|-------|
| ODF `rep3-virt` (balanced profile) | 32 | 31,936 | 3.49 ms | Three-replica RBD |
| ODF `rep3-virt` (performance profile) | 48 | 47,904 | 4.55 ms | Same redundancy, +50% capacity from doubling OSD CPU and memory |
| ODF `rep2` (balanced) | 40 | 39,920 | 4.23 ms | Two-replica RBD, +25% capacity over `rep3-virt` balanced |
| ODF `rep1` (balanced) | 64 | 63,872 | 2.54 ms | Single replica, +100% capacity, no redundancy |
| ODF `rep3-virt` at 100 IOPS per VM | 64 | 12,672 | 3.00 ms | Same pool with 5 times lighter load, 2 times the VM density |
| IBM Cloud File CSI (3000 IOPS profile) | 96 or more | 47,904 or more | 0.63 ms | NFS, no storage ceiling reached, stopped by provisioning quota |

A later run of `rep2` at 500 IOPS per VM with the same SLA on the same cluster reached 20 VMs, and a later `rep3-virt` run reached 16 VMs. The OSD resource profile of those runs is not recorded, and the OSDs had been restarted since the earlier runs, so they are not comparable with the `balanced` results in this table. [Compare ROKS and VMware VCF storage performance for VMs](roks-vs-vcf-comparison.md) uses the later run.

What the ODF rows show:

1. **Replica count has a measurable cost.** `rep3` to `rep2` gives about 25 percent more capacity at the balanced profile. `rep2` to `rep1` gives about 60 percent more, because removing the last replica removes the wait for the slowest of N OSDs.
2. **OSD resources matter as much as replica count.** The `performance` profile (2 vCPU and 5 GiB to 4 vCPU and 8 GiB per OSD) lifts the `rep3-virt` ceiling from 32 to 48 VMs, the same as `rep2` balanced, with no loss of redundancy. The gain is small at low load and large under load. At 64 VMs balanced `rep3` reaches 851 ms p99 and performance `rep3` stays at 6.06 ms.
3. **Per-VM overhead limits VM density separately from IOPS.** Cutting the per-VM rate from 500 to 100 IOPS only doubles the VM ceiling (32 to 64). Aggregate IOPS at the ceiling falls from 31.9 thousand to 12.7 thousand. Each VM adds a fixed cost: an RBD image, a krbd client connection, watch and notify traffic and pod scheduling. Lighter VMs do not give proportionally more VMs on a small cluster.

## Ranking results: one VM, uncapped

| Pool | Random read IOPS | Random write IOPS | Random read p99 | Random write p99 | Seq read | Seq write |
|------|-----------------:|------------------:|----------------:|-----------------:|---------:|----------:|
| `rep2` | 61,490 | 43,326 | 3.39 ms | 15.27 ms | 5,737 MiB/s | 2,871 MiB/s |
| `rep3` | 52,347 | 34,544 | 3.56 ms | 33.16 ms | 6,312 MiB/s | 2,983 MiB/s |
| `rep3-virt` | 52,170 | 35,435 | 3.59 ms | 28.70 ms | 6,338 MiB/s | 2,926 MiB/s |
| `cephfs-rep3` | 53,586 | 29,139 | 5.01 ms | 12.52 ms | 4,980 MiB/s | 1,297 MiB/s |
| `ec-2-1` | 44,862 | 13,132 | 5.08 ms | 89.65 ms | 3,668 MiB/s | 2,794 MiB/s |
| `ibmc-vpc-file-3000-iops` | 2,997 | 2,997 | 62.13 ms | 51.64 ms | 188 MiB/s | 188 MiB/s |
| `ibmc-vpc-file-1000-iops` | 997 | 997 | 170.92 ms | 139.46 ms | 64 MiB/s | 63 MiB/s |
| `ibmc-vpc-file-500-iops` | 497 | 497 | 350.22 ms | 341.84 ms | 31 MiB/s | 31 MiB/s |

- `rep2` leads random IOPS: 61 thousand random read and 43 thousand random write. One fewer replica acknowledgement than `rep3` gives about 18 percent more read IOPS and 25 percent more write IOPS.
- `rep3` leads sequential throughput by a small margin over `rep3-virt`: 6.3 GiB/s read and about 3 GiB/s write. One client nearly saturates the NVMe stack.
- `cephfs-rep3` reaches 53 thousand random read IOPS. It is slower for sequential and write workloads because the MDS adds a coordination layer.
- `ec-2-1` has the slowest writes (90 ms p99), because every write re-encodes data and coding chunks.
- IBM Cloud File CSI reaches its provisioned IOPS cap exactly. The 3000 IOPS profile gives 2,997 IOPS. Its p99 of 52 to 62 ms comes from the cap.

## Method fix

An early scale test on `rep3-virt` showed a ceiling of 6 VMs and about 6,000 IOPS, with p99 rising from under 3 ms at 5 VMs or fewer to 50 to 150 ms at 7 to 8 VMs. That ceiling came from the method. Two effects added up:

1. **Sparse RBD allocation.** RBD images are thin provisioned. The first write to a 4 MB object costs an allocation round trip. When fio started measuring at once, the first VMs measured allocation cost instead of steady-state I/O.
2. **Staggered fio starts.** The runner started fio as each VM finished booting, so VMs in a batch started up to about 30 seconds apart. The first VM ran alone and then met a latency cliff as the others joined. The result was a split distribution of per-VM p99 (some at 2 ms, others at 150 ms), and the worst VM set the step p99.

The fix has two parts, and both are required:

- **Prefill** the fio test file with a sequential `bs=4M, direct=1` pass before measurement, gated on `filename=fio-testfile` in the fio profile.
- **Synchronized start** by a wall-clock barrier. Each ramp step sets `FIO_START_EPOCH = now + SCALE_SYNC_BARRIER_SECS` and the cloud-init runner sleeps until that time.

Prefill alone still shows the artifact, because a lone VM measures during other VMs' prefill. With both in place the per-VM p99 is uniform. The `rep3-virt` ceiling at 5 ms p99 is 32 VMs, 32 thousand IOPS and 3.49 ms, which is 5 times the early figure.

The prefill also applies to `--rank`. The profiles `random-rw`, `sequential-rw` and `mixed-70-30` carry `filename=fio-testfile` in their `[global]` block. Ranking results from before that change under-report RBD write performance, especially write p99, which sparse allocation inflated in the first 10 seconds of the 60-second window. Earlier reports of ODF write p99 of 193 to 354 ms came from this effect. Single-VM uncapped write p99 on replicated pools is 13 to 33 ms.

## Two tests, two questions

| Aspect | `--scale-test` | `--rank` |
|---|---|---|
| Question | How many VMs can this pool sustain at moderate intensity? | How fast can one VM go? |
| VM count | Ramped: 1, 2, 4, up to the ceiling | Always 1 |
| Per-VM IOPS | Capped (default 500) | Uncapped |
| fio profile | `mixed-70-30-rated` (single randrw job) | `random-rw`, `sequential-rw`, `mixed-70-30` (three runs per pool) |
| Pass criterion | Write p99 against the SLA (default 5 ms) | Always passes, pure measurement |
| Favours | Backends with low per-operation latency at moderate load | Backends with high single-client throughput |
| Typical winner | IBM Cloud File CSI | ODF |

The two tests give opposite winners on the same hardware:

- Scale test, `rep3-virt` at 32 VMs (500 IOPS per VM): 32 thousand IOPS at 3.49 ms p99. File CSI 3000 at the same VM count delivers similar IOPS at under 1 ms p99.
- Ranking, `rep3-virt` single VM uncapped: 52 thousand random read IOPS at 3.59 ms p99. File CSI 3000 delivers about 3 thousand IOPS at 62 ms p99, because the 3,000 IOPS cap binds.

The test that matches the workload's real usage pattern gives the relevant answer.

## Test setup

Every backend and step used the same parameters.

| Parameter | Value |
|-----------|-------|
| VM size | small (2 vCPU, 4 GiB RAM) |
| PVC size | 150 GiB |
| fio profile | `mixed-70-30-rated.fio` (70% read, 30% write, 4 KiB, randrw, `direct=1`, `time_based`) |
| Per-VM IOPS cap | 500 |
| Queue depth | 32, numjobs=1 |
| File size | 10 GiB |
| Measurement runtime | 60 s after a 60 s ramp |
| Latency SLA | 5 ms write p99 |
| Sync barrier | 500 s |
| Prefill | Sequential `bs=4M, direct=1` write across the test file before measurement |

The ramp doubles the VM count (1, 2, 4, 8, 16, 32, 64) until the SLA is breached or Kubernetes cannot schedule the VMs. On a breach, it fills in linearly between the last passing count and the first failing count.

## Per-pool ramp data

### ODF `rep3-virt` (`ocs-storagecluster-ceph-rbd-virtualization`)

| VMs | Total IOPS | avg p50 | avg p95 | max p99 | SLA pass |
|----:|-----------:|--------:|--------:|--------:|:--------:|
| 1 | 499 | 1.47 ms | 1.96 ms | 2.77 ms | Yes |
| 2 | 998 | 1.24 ms | 1.68 ms | 2.54 ms | Yes |
| 4 | 1,996 | 1.09 ms | 1.40 ms | 2.31 ms | Yes |
| 8 | 3,992 | 0.95 ms | 1.24 ms | 2.21 ms | Yes |
| 16 | 7,984 | 0.91 ms | 1.14 ms | 2.31 ms | Yes |
| **32** | **31,936** | **1.04 ms** | **1.56 ms** | **3.49 ms** | Yes |
| 40 | 19,960 | 1.16 ms | 5.67 ms | 15.14 ms | No |
| 64 | 54,369 | 52.44 ms | 115.21 ms | 851.44 ms | No (collapse) |

The ceiling is 32 VMs, 31,936 IOPS and 3.49 ms. At 40 VMs p95 is already over 5 ms. At 64 VMs the queues have collapsed.

### ODF `rep2` (custom `perf-test-sc-rep2`)

| VMs | Total IOPS | avg p50 | avg p95 | max p99 | SLA pass |
|----:|-----------:|--------:|--------:|--------:|:--------:|
| 32 | 31,936 | 0.90 ms | 1.20 ms | 2.51 ms | Yes |
| **40** | **39,920** | **0.95 ms** | **1.71 ms** | **4.23 ms** | Yes |
| 48 | 47,904 | 1.05 ms | 5.06 ms | 9.90 ms | No (5 ms SLA) |
| 56 | 54,890 | 1.28 ms | 9.90 ms | 38.54 ms | No |
| 64 | 63,872 | 5.20 ms | 15.91 ms | 80.22 ms | No |

The ceiling at the 5 ms SLA is 40 VMs, 39,920 IOPS and 4.23 ms. At a 15 ms SLA `rep2` carries 48 VMs, 48 thousand IOPS and 9.90 ms.

### ODF `rep1` (custom `perf-test-sc-rep1`, no redundancy)

| VMs | Total IOPS | avg p50 | avg p95 | max p99 | SLA pass |
|----:|-----------:|--------:|--------:|--------:|:--------:|
| 32 | 31,936 | 0.59 ms | 0.81 ms | 1.65 ms | Yes |
| **64** | **63,872** | **0.66 ms** | **0.97 ms** | **2.54 ms** | Yes |
| 80 | 39,920 | 0.73 ms | 2.79 ms | 32.37 ms | No |
| 128 | n/a | n/a | n/a | n/a | No (VMs failed to schedule on 3 workers) |

The ceiling is 64 VMs, 63,872 IOPS and 2.54 ms. `resource_ceiling` is false, so the limit at 80 VMs is Ceph saturation, not Kubernetes exhaustion. The exact knee lies between 64 and 80 VMs. A 72-VM step is not measured.

### ODF `rep3-virt` with `resourceProfile: performance`

The only change is `StorageCluster.spec.resourceProfile` from `balanced` to `performance` (each OSD from 2 vCPU and 5 GiB to 4 vCPU and 8 GiB). The run used `SCALE_SYNC_BARRIER_SECS=500 SCALE_PHASE1_START=32`.

| VMs | Total IOPS | avg p50 | avg p95 | max p99 | SLA pass |
|----:|-----------:|--------:|--------:|--------:|:--------:|
| 32 | 31,936 | 1.03 ms | 1.49 ms | 3.16 ms | Yes |
| 40 | 19,960 | 1.11 ms | 1.90 ms | 3.78 ms | Yes |
| **48** | **47,904** | **1.20 ms** | **2.33 ms** | **4.55 ms** | Yes |
| 56 | 27,944 | 1.32 ms | 2.99 ms | 5.41 ms | No (just over) |
| 64 | 31,936 | 1.44 ms | 3.77 ms | 6.06 ms | No |

The ceiling is 48 VMs, 47,904 IOPS and 4.55 ms, which is 50 percent more than `balanced`. Same VM counts, `balanced` against `performance` p99:

| VMs | balanced p99 | performance p99 | Change |
|----:|-------------:|----------------:|-------:|
| 32 | 3.49 ms | 3.16 ms | -9% |
| 40 | 15.14 ms | 3.78 ms | -75% (4 times) |
| 48 | not measured | 4.55 ms (passes) | ceiling at `performance` |
| 56 | not measured | 5.41 ms | just over the SLA |
| 64 | 851 ms (collapse) | 6.06 ms | -99% (140 times) |

The gap appears only past 32 VMs. At low load the OSDs are not CPU-bound. Under high load the extra CPU prevents the queue collapse that `balanced` shows between 40 and 64 VMs.

## Ranking and low-rate data

### Ranking, single VM, uncapped

The run used `./04-run-tests.sh --rank`, with three tests per pool (`random-rw` at 4 KiB, `sequential-rw` at 1 MiB, `mixed-70-30` at 4 KiB). It used one medium VM (4 vCPU, 8 GiB), a 150 GiB PVC, concurrency 1, 60 s runtime and 10 s ramp.

Random read and write (4 KiB; `randread` then `randwrite` with `stonewall`, both on the prefilled `fio-testfile`):

| Pool | Random read IOPS | Random write IOPS | Random read p99 | Random write p99 |
|------|-----------------:|------------------:|----------------:|-----------------:|
| `rep2` | 61,490 | 43,326 | 3.39 ms | 15.27 ms |
| `cephfs-rep3` | 53,586 | 29,139 | 5.01 ms | 12.52 ms |
| `rep3` | 52,347 | 34,544 | 3.56 ms | 33.16 ms |
| `rep3-virt` | 52,170 | 35,435 | 3.59 ms | 28.70 ms |
| `ec-2-1` | 44,862 | 13,132 | 5.08 ms | 89.65 ms |
| `ibmc-vpc-file-3000-iops` | 2,997 | 2,997 | 62.13 ms | 51.64 ms |
| `ibmc-vpc-file-1000-iops` | 997 | 997 | 170.92 ms | 139.46 ms |
| `ibmc-vpc-file-500-iops` | 497 | 497 | 350.22 ms | 341.84 ms |

Sequential read and write (1 MiB; `seqread` then `seqwrite` with `stonewall`):

| Pool | Read IOPS | Write IOPS | Read BW | Write BW |
|------|----------:|-----------:|--------:|---------:|
| `rep3-virt` | 6,338 | 2,926 | 6,338 MiB/s | 2,926 MiB/s |
| `rep3` | 6,310 | 2,981 | 6,312 MiB/s | 2,983 MiB/s |
| `rep2` | 5,735 | 2,868 | 5,737 MiB/s | 2,871 MiB/s |
| `cephfs-rep3` | 4,978 | 1,294 | 4,980 MiB/s | 1,297 MiB/s |
| `ec-2-1` | 3,666 | 2,791 | 3,668 MiB/s | 2,794 MiB/s |
| `ibmc-vpc-file-3000-iops` | 185 | 185 | 188 MiB/s | 188 MiB/s |
| `ibmc-vpc-file-1000-iops` | 62 | 60 | 64 MiB/s | 63 MiB/s |
| `ibmc-vpc-file-500-iops` | 29 | 29 | 31 MiB/s | 31 MiB/s |

Pools missing from the tables:

- `rep3-enc` failed every test because it needs an IBM Key Protect secret that is not installed.
- `cephfs-rep2` failed every test because its PVCs cannot bind: the custom CephFilesystem is not in the CephFS CSI authentication capabilities.
- `rep1` was deleted between the scale test and the ranking run. Rook's `ok-to-stop` check refuses to restart OSDs while a size-1 pool exists, and the profile change needs OSD restarts. The `rep1` scale-test results in the `rep1` ramp table remain valid.
- The `random-rw` and `sequential-rw` profiles have two `[job]` sections joined with `stonewall`. The results are in `jobs[0]` (read) and `jobs[1]` (write) of the fio JSON. The table values come from both slots. Reading only `jobs[0]` under-states write performance.

## Low-rate and File CSI ramp data

### ODF `rep3-virt` at 100 IOPS per VM

The run used a rate cap of 100 IOPS per VM, closer to a busy application server than a saturated database. It used `SCALE_SYNC_BARRIER_SECS=500 SCALE_PHASE1_START=32 ./04-run-tests.sh --scale-test --pool rep3-virt --rate-iops 100`.

| VMs | Total IOPS | avg p50 | avg p95 | max p99 | SLA pass |
|----:|-----------:|--------:|--------:|--------:|:--------:|
| 32 | 6,336 | 1.04 ms | 1.32 ms | 2.64 ms | Yes |
| **64** | **12,672** | **0.99 ms** | **1.26 ms** | **3.00 ms** | Yes |
| 80 | 15,840 | 1.05 ms | 44.78 ms | 316.67 ms | No (cliff) |
| 128 | n/a | n/a | n/a | n/a | No (Kubernetes resource ceiling) |

The storage ceiling is 64 VMs, 12,672 IOPS and 3.00 ms p99. The 128-VM step reached the same Kubernetes limit as the 500 IOPS run. Node CPU and memory for VM scheduling cap the cluster at about 120 VMs regardless of per-VM I/O.

| Test | VMs at ceiling | Aggregate IOPS at ceiling | p99 at ceiling | Cliff at next step |
|------|--------------:|-------------------------:|--------------:|-------------------:|
| 500 IOPS per VM, balanced | 32 | 31,936 | 3.49 ms | 851 ms at 64 VMs |
| 500 IOPS per VM, performance | 48 | 47,904 | 4.55 ms | 5.41 ms at 56 VMs (gradual) |
| 100 IOPS per VM, balanced | 64 | 12,672 | 3.00 ms | 316 ms at 80 VMs |

Cutting the rate from 500 to 100 IOPS per VM only doubled the VM ceiling, and the aggregate IOPS ceiling fell from 32 thousand to 12.7 thousand. The 80-VM cliff at 100 IOPS per VM occurs at only 16 thousand aggregate IOPS. The limit is per-VM overhead at the storage layer. Each VM adds an RBD image (its own PG-primary set, RADOS watch and notify traffic, image metadata), a krbd client connection per host, its own fio queue, cloud-init and sshd processes and pod scheduling cost. For a 200-VM cluster, plan 6 or more workers regardless of per-VM intensity.

### IBM Cloud File CSI 3000 IOPS profile (`ibmc-vpc-file-3000-iops`)

| VMs | Total IOPS | avg p50 | avg p95 | max p99 | SLA pass |
|----:|-----------:|--------:|--------:|--------:|:--------:|
| 1 | 499 | 0.51 ms | 0.68 ms | 0.77 ms | Yes |
| 8 | 3,992 | 0.40 ms | 0.56 ms | 0.68 ms | Yes |
| 32 | 15,968 | 0.38 ms | 0.52 ms | 0.69 ms | Yes |
| 64 | 31,936 | 0.36 ms | 0.49 ms | 0.65 ms | Yes |
| **96** | **47,904** | **0.35 ms** | **0.47 ms** | **0.63 ms** | Yes |

The File CSI ramp never breaches the SLA. It stops at 96 VMs because of the IBM Cloud File provisioning quota (NFS shares per account), not because of storage performance. Latency stays under 1 ms and falls slightly as VM count rises.

## Why the numbers look this way

### OSD CPU caps the ceiling under high load

The `balanced` profile gives each OSD `cpu=2, mem=5Gi` (request equals limit). Under saturating load each OSD does RADOS request handling, replication coordination with peer OSDs, BlueStore write batching and journal sync, so the knee comes earlier and the collapse is sharper. The `performance` profile gives `cpu=4, mem=8Gi`. The extra CPU lets OSDs absorb more concurrent I/O before they queue, and the extra memory raises the BlueStore cache hit rate. At 64 VMs `balanced` reaches 851 ms and `performance` stays under 7 ms. On NVMe the OSD CPU is usually the bottleneck, not the drive.

### Each replica is a synchronous acknowledgement on the write path

A Ceph RBD write is acknowledged only after every replica OSD has committed it to its journal. In a 3-replica pool the primary sends the write to two secondaries in parallel and waits for both. The latency is the maximum of three OSD commit times, and OSD commit times have a long tail. Going from `rep3` to `rep2` changes the maximum of 3 to a maximum of 2. Going from `rep2` to `rep1` removes the last wait, so latency drops to one OSD's commit time.

- `rep3` to `rep2`: 25 percent more VMs, and p99 at 32 VMs improves by 25 percent.
- `rep2` to `rep1`: 60 percent more VMs, and p99 at 32 VMs improves by 34 percent.

### Why IBM Cloud File CSI has low latency here

ODF runs inside the cluster on the workers' NVMe drives, so every I/O crosses the Ceph stack (RADOS, OSD, replication, BlueStore). IBM Cloud File is a managed NFS service on dedicated storage backends. The worker sees a network-attached NFS mount with an enforced IOPS cap. Two architecture facts explain the sub-millisecond p99:

1. The NFS backend replicates inside the service and does not block the client acknowledgement on cross-replica coordination.
2. The worker CPU does not run OSD daemons, BlueStore or RBD client code.

The 96-VM File CSI ceiling is a provisioning limit. The ranking results do reach the true per-VM ceiling, because each share is capped at its provisioned IOPS (497, 997 and 2,997).

## Durability

| Pool | Replicas | Tolerates loss of | After a second failure |
|------|---------:|-------------------|------------------------|
| `rep3` | 3 | 2 OSDs or 2 nodes | Degraded but available |
| `rep2` | 2 | 1 OSD or 1 node | Data is unavailable until recovery |
| `rep1` | 1 | None | Any OSD failure loses data |

On a 3-node cluster a node failure leaves `rep2` with 2 healthy copies of every object and recovery starts from scratch. A second failure in the recovery window, as can happen in maintenance or upgrades, loses data. `rep1` has the highest ceiling and fits only data that can be lost, such as reproducible test data.

## Reproduce the runs

All ramps ran on the same cluster with `04-run-tests.sh`. To reproduce on a similar 3-worker bare metal ROKS cluster, create the custom pools once and then run each pool in turn. Each takes about 1 to 2 hours.

```bash
./01-setup-storage-pools.sh
SCALE_SYNC_BARRIER_SECS=500 ./04-run-tests.sh --scale-test --pool rep3-virt
SCALE_SYNC_BARRIER_SECS=500 ./04-run-tests.sh --scale-test --pool rep2
SCALE_SYNC_BARRIER_SECS=500 ./04-run-tests.sh --scale-test --pool rep1
SCALE_SYNC_BARRIER_SECS=500 ./04-run-tests.sh --scale-test --pool ibmc-vpc-file-3000-iops
```

`SCALE_PHASE1_START` starts the doubling phase at a higher VM count when a pool is known to pass the early steps:

```bash
SCALE_SYNC_BARRIER_SECS=500 SCALE_PHASE1_START=32 \
  ./04-run-tests.sh --scale-test --pool rep1
```

Per-step output is in `results/scale-test/<pool>/step-NNN-vms/` and the aggregated ramp is in `results/scale-test/<pool>/ramp.csv`. The `rep1` pool needs `requireSafeReplicaSize: false`, because Ceph refuses size 1 with the safety flag on. `01-setup-storage-pools.sh` sets it.

### Switch the OSD resource profile

```bash
oc patch storagecluster ocs-storagecluster -n openshift-storage \
  --type=merge -p '{"spec":{"resourceProfile":"performance"}}'

watch "oc get pod -n openshift-storage -l app=rook-ceph-osd \
  -o json | jq -r '[.items[].spec.containers[] | select(.name==\"osd\") \
  | .resources.requests.cpu] | unique'"
```

All 24 OSDs roll one host at a time, which takes about 15 to 25 minutes. Rook's `ok-to-stop` check refuses to roll any OSD while a `rep1` pool exists, because stopping an OSD could lose data. Delete any `rep1` CephBlockPool before a profile change:

```bash
oc delete sc perf-test-sc-rep1
oc delete cephblockpool perf-test-rep1 -n openshift-storage
```

## Limits of the results

- **3-worker cluster.** The ODF ceilings reflect this hardware.
- **Single zone.** Multi-zone ODF adds cross-zone replication latency to every write. [Compare ODF clusters across zone layouts](../odf-cluster-comparison.md) measures that effect.
- **One scale-test profile.** `mixed-70-30-rated.fio` at 4 KiB and QD 32 is one workload. The RBD write path is the one most affected by replica count.
- **The `rep1` knee is not pinned.** It lies between 64 and 80 VMs.
- **The File CSI ceiling is a provisioning limit.** The NFS share quota ran out before File CSI saturated.
- **PG autoscaler state.** The `rep3` pool has a long-converged PG count. The custom `rep2` and `rep1` pools use `targetSizeRatio: 0.1` so their PG count converges in the same way. Without it, custom pools start with 1 PG and show about 6 times worse results.
- **Ranking is single-VM and uncapped.** A 50 thousand IOPS reading at 3.6 ms p99 is the headroom of one client, not a per-VM figure at scale.
- **Cluster state.** An earlier ranking attempt produced `exit code 127` failures on RBD pools while the OSDs rolled back from `performance` to `balanced`. The run is valid only after the OSD roll finishes.

## Conclusions

1. The 6-VM ODF ceiling in the early runs came from sparse RBD allocation and staggered fio starts. The prefill, the synchronized start and `filename=fio-testfile` in the three ranking profiles are the default in `04-run-tests.sh`, `cloud-init/fio-runner.yaml` and the affected `fio-profiles/*.fio` files.
2. The `rep3-virt` balanced ceiling is 32 VMs, 32 thousand IOPS and 3.49 ms p99.
3. OSD resources are a first-order lever. The `performance` profile lifts the `rep3-virt` ceiling by 50 percent (32 to 48 VMs) and cuts p99 at 64 VMs from 851 ms to 6 ms.
4. Replica count is the second lever. At the balanced profile `rep3` to `rep2` gives +25 percent capacity and `rep3` to `rep1` gives +100 percent.
5. `rep3-virt` on the `performance` profile gives `rep2`-class capacity with three-way redundancy.
6. Per-VM overhead is a separate capacity limit. At 100 IOPS per VM the ceiling is 64 VMs, 2 times the 500 IOPS ceiling. More VMs need more workers.
7. For one uncapped VM, ODF delivers 14 to 34 times the IOPS of IBM Cloud File CSI. `rep2` gives 61 thousand random read IOPS and File CSI 3000 gives 3 thousand.
8. The difference between the two tests comes from architecture. File CSI replicates off-host and asynchronously, which wins at moderate per-VM load. ODF streams from many OSDs to one client, which wins for per-VM throughput.

Capacity by configuration on a 3-node bare metal ROKS cluster running VMs on RBD:

| Configuration | Scale-test ceiling | Single-VM ranking | Note |
|---|---|---|---|
| `rep3-virt`, `performance` profile | 48 VMs, 48k IOPS, 4.55 ms | 52k random read IOPS | Needs CPU headroom for the OSDs |
| `rep3-virt`, `balanced` profile | 32 VMs, 32k IOPS, 3.49 ms | 52k random read IOPS | Default profile |
| `rep1` | 64 VMs, 64k IOPS, 2.54 ms | not measured | No redundancy |
| IBM Cloud File CSI 3000 | 96 or more VMs, 96k or more IOPS, 0.63 ms | 3k IOPS | A single VM is capped at 3,000 IOPS |

## Next steps

- Read [Tune ODF OSD resources on ROKS](odf-osd-resource-tuning-2026-06-04.md) for the OSD CPU lever at 32 VMs, uncapped.
- Read [Compare ROKS and VMware VCF storage performance for VMs](roks-vs-vcf-comparison.md) for the same pools against VMware.
- The scale-test design is in [the auto-ramp design](../plans/2026-04-21-scale-test-auto-ramp-design.md).

## Where these come from

- Repository files `reports/scale-test-*.html`, `results/scale-test/`, `reports/results-perf-20260526-214036.csv`. See `evidence/odf-replication-scale-comparison.md`.
- [Ceph placement groups](https://docs.ceph.com/en/reef/rados/operations/placement-groups/)
- [Ceph block device (RBD)](https://docs.ceph.com/en/reef/rbd/)
- [IBM Cloud File Storage for VPC profiles](https://cloud.ibm.com/docs/vpc?topic=vpc-file-storage-profiles)
