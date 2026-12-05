# Tune ODF OSD resources on ROKS to lift VM IOPS

Tripling per-OSD CPU on a saturated rep3-virt pool raised aggregate IOPS 2.89 times and cut write p99 by 5 times at 32 VMs on ROKS bare metal.

![OSD resources changed in the tuning test. 32 test VMs write to the 3-way replicated rep3-virt pool. The pool sits on 24 OSDs that run either at the default 2 vCPU and 5 GiB or at big-osd 6 vCPU and 24 GiB. The StorageCluster field storageDeviceSets[0].resources sets the OSD size.](images/odf-osd-resource-tuning.drawio.svg)

[Download the editable diagram](images/odf-osd-resource-tuning.drawio.svg). Grey labels are the test VMs and the pool they write to. Bold labels are the OSD sizes compared and the field that sets them.

1. OSD size before the change (the baseline): 2 vCPU and 5 GiB per OSD.
2. OSD size after the change (`big-osd`): 6 vCPU and 24 GiB per OSD.
3. The StorageCluster field that sets the OSD size: `storageDeviceSets[0].resources`.

[Back to Documentation Index](../index.md)

## Terms used in this page

- **OSD (object storage daemon)**: the Ceph process that stores data on one drive. One OSD runs per drive.
- **`rep3-virt`**: a 3-way replicated RBD pool with the virtualization-optimised StorageClass `ocs-storagecluster-ceph-rbd-virtualization`.
- **Resource profile**: an ODF setting that sets OSD CPU and memory. `balanced` is the default (2 vCPU, 5 GiB).
- **`default` and `big-osd`**: the two tune configs compared. `default` leaves the profile alone. `big-osd` sets 6 vCPU and 24 GiB per OSD.
- **StorageCluster**: the ODF custom resource that sets how ODF configures Ceph.
- **MachineConfigPool (MCP)**: the OpenShift object that rolls node-level configuration to a group of workers.
- **QD (queue depth)**: the number of I/O requests kept in flight.
- **p50, p95, p99 latency**: the latency that 50, 95 and 99 percent of operations beat.
- **Rate cap**: the IOPS limit set on each VM.
- **SLA**: the write p99 limit the scale test checks. Here it is 5 ms.

## Summary

| Metric | `default` (2 vCPU, 5 GiB per OSD) | `big-osd` (6 vCPU, 24 GiB per OSD) | Change |
|---|---|---|---|
| Aggregate IOPS (32 VMs, QD 32, uncapped) | 118,847 | 343,107 | 2.89 times |
| Aggregate bandwidth | 464.2 MB/s | 1,340.3 MB/s | 2.89 times |
| Write p99 (32 VMs, QD 32, uncapped) | 263.2 ms | 52.7 ms | 5.0 times lower |
| Read p99 (32 VMs, QD 32, uncapped) | 283.1 ms | 30.0 ms | 9.4 times lower |
| Write p99 (32 VMs, QD 32, 500 IOPS per VM cap) | 308.3 ms | 158.3 ms | 1.95 times lower |

An IBM internal ROVS test slide states that the default OSD size (4 vCPU and 8 GB per OSD) limits dense VM workloads on ODF. It reports that about 66 percent of host resources per OSD (8 vCPU and 64 GB) lifts IOPS about 2 times. It also reports a latency drop from about 200 ms to under 1 ms for reads and about 2 ms for writes at 200 VMs. That slide used larger hosts, 200 VMs and an effective `performance` profile as its default. This page tests the same lever on a smaller cluster with the default `balanced` profile. The direction of the result matches the slide.

## Cluster

| Property | Value |
|---|---|
| Cluster | ROKS in eu-de, single zone eu-de-2 |
| Workers | 3 of `bx2d.metal.96x384` (96 vCPU, 384 GiB, NVMe) |
| ODF operator | `odf-operator.v4.20.7-rhodf` |
| StorageCluster | `ocs-storagecluster`, `resourceProfile: balanced` |
| OSDs | 24 (8 per host; one StorageDeviceSet with count 8 and replica 3) |
| OSD per pod at baseline | 2 vCPU, 5 GiB (balanced profile defaults) |
| Target pool | `rep3-virt` |
| Allocatable cluster-wide | about 240 vCPU and 960 GiB (about 83 percent of raw 288 vCPU and 1,152 GiB) |

The cluster reported `HEALTH_OK` at baseline. It has no MachineConfigPool, because IBM Cloud owns the lifecycle of ROKS managed workers.

## Method

Each run uses `09-run-tune-sweep.sh`. For each run:

1. Snapshot the StorageCluster state (`resourceProfile`, `storageDeviceSets[0].resources`, MachineConfig presence).
2. For each tune config in order:
   1. Apply the config: patch the StorageCluster and wait until the OSD pod specs converge.
   2. Create N small VMs (2 vCPU, 4 GiB, 150 GiB RBD data disk).
   3. Prefill the 10 GiB fio test file on each data disk with a sequential write.
   4. Wait on a wall-clock barrier so all VMs start measuring together.
   5. For each QD: render fio with the new `IODEPTH`, replace the fio config in the VM over SSH, restart the fio service, wait for completion, collect the per-VM `*-fio.json` and aggregate into `qd.csv`.
   6. Delete the VMs.
3. Restore the cluster to the snapshot state.
4. Generate the `--compare-tuning` HTML report.

### Workload

| Parameter | Value |
|---|---|
| Profile | `mixed-70-30-rated.fio` (70 % random read, 30 % random write, 4 KiB blocks) |
| Direct I/O | `direct=1`, which bypasses the VM page cache and uses the RBD path |
| File size | 10 GiB per VM, fully prefilled |
| Runtime | 60 s plus 30 s ramp |
| numjobs | 1 per VM |

### Tune configs

```
TUNE_CONFIGS[default]  = profile=balanced cstate=on  (no override, 2 vCPU and 5 GiB per OSD)
TUNE_CONFIGS[big-osd]  = osd_cpu=6 osd_mem=24Gi      (3 times the CPU, about 5 times the memory per OSD)
```

The `cstate-off` and `big-osd+cstate-off` variants do not work on ROKS, because the cluster has no MachineConfigPool.

### Runs

| Config set | Fixed VMs | QD list | Rate cap (IOPS per VM) | Purpose |
|---|---|---|---|---|
| default, big-osd | 4 | 1, 32 | 250 | Check the orchestration end to end (no comparison data) |
| default, big-osd | 32 | 1, 32 | 500 | Rate-capped saturation |
| default, big-osd | 32 | 32 | 0 (uncapped) | Maximum throughput |

## Results

### Rate-capped at 500 IOPS per VM

Every VM is capped at 500 IOPS, about 250 read and 250 write at the 70/30 mix. Offered load is 32 times 500 reads plus writes, 32,000 IOPS. Latencies are in milliseconds.

| Config | QD | Read IOPS | Write IOPS | Total IOPS | BW (MB/s) | Read p50 | Read p95 | Read p99 | Write p50 | Write p95 | Write p99 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| default | 1 | 16,000 | 15,572 | 31,572 | 123.3 | 0.419 | 0.654 | 5.997 | 0.955 | 2.472 | 10.682 |
| default | 32 | 16,000 | 16,000 | 32,000 | 125.0 | 0.466 | 12.949 | 191.889 | 0.995 | 23.962 | 308.281 |
| big-osd | 1 | 16,000 | 15,289 | 31,289 | 122.2 | 0.408 | 0.694 | 6.259 | 0.926 | 2.817 | 11.469 |
| big-osd | 32 | 16,000 | 16,000 | 32,000 | 125.0 | 0.453 | 11.014 | 200.278 | 0.978 | 13.291 | 158.335 |

- Both configs reach the offered-load cap. Aggregate IOPS is identical at 32,000.
- At QD 1 the latencies are the same within noise. The OSDs are not busy enough for CPU sizing to matter.
- At QD 32 the `default` write p99 reaches 308 ms. The OSD event loop cannot drain the 1,024 in-flight requests fast enough.
- `big-osd` cuts write p99 by 49 percent (308 ms to 158 ms) under the same offered load. Only OSD CPU and memory differ.
- Read p99 does not separate (about 190 to 200 ms for both). A rep3 read goes to the primary OSD only and carries no cross-OSD coordination, so the cluster-wide queue depth limits reads at this density.
- Both configs miss the 5 ms SLA.

### Uncapped (`rate_iops=0`)

Without the cap, each VM pushes fio as hard as it can, which shows the ceiling of each config. Latencies are in milliseconds.

| Config | QD | Read IOPS | Write IOPS | Total IOPS | BW (MB/s) | Read p50 | Read p95 | Read p99 | Write p50 | Write p95 | Write p99 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| default | 32 | 83,131 | 35,716 | 118,847 | 464.2 | 1.380 | 42.445 | 283.116 | 4.753 | 75.522 | 263.193 |
| big-osd | 32 | 240,119 | 102,988 | 343,107 | 1,340.3 | 1.742 | 5.319 | 30.015 | 3.164 | 9.680 | 52.691 |

- Aggregate IOPS rose 2.89 times (119 thousand to 343 thousand). The slide reports 2 times. This test started from `balanced` (2 vCPU per OSD) against the slide's effective `performance` baseline (4 vCPU) and tripled the CPU instead of doubling it.
- Bandwidth rose 2.89 times (464 to 1,340 MB/s). The block size is constant at 4 KiB, so IOPS and bandwidth move together.
- Both configs keep the 70/30 mix (83 to 35 on `default`, 240 to 103 on `big-osd`).
- Read p99 fell 9.4 times (283 ms to 30 ms) and write p99 fell 5.0 times (263 ms to 53 ms). The write path does the most CPU work (3-way replication coordination, journal and BlueStore commit).
- p50 latencies barely moved. The `big-osd` read p50 is slightly higher (1.38 ms to 1.74 ms) because the cluster does 3 times the work. The write p50 improved (4.75 ms to 3.16 ms).
- Neither config meets the 5 ms SLA. `big-osd` is still at 53 ms write p99, so the cluster is past its sustainable density for this workload.

### Same load and each ceiling

| | `default` ceiling | `big-osd` ceiling | Change |
|---|---|---|---|
| Total IOPS | 118,847 | 343,107 | 2.89 times |
| Read p99 | 283 ms | 30 ms | 9.4 times lower |
| Write p99 | 263 ms | 53 ms | 5.0 times lower |

| | `default` at matched (rate-capped) load | `big-osd` at matched (rate-capped) load | Change |
|---|---|---|---|
| Total IOPS | 32,000 | 32,000 | identical (capped) |
| Write p99 | 308 ms | 158 ms | 1.95 times lower |

For capacity planning, `big-osd` carries 2.89 times the offered load before the cluster reaches the same exhausted state. At any fixed offered load, `big-osd` carries it with half the write-tail latency.

## Why the lift is large

Three factors combine:

1. The `default` starts from `balanced` (2 vCPU and 5 GiB per OSD), not `performance`. Going from 2 to 6 vCPU is 3 times. The slide's step from 4 to 8 vCPU is 2 times. The ratio approximates the IOPS lift when the OSDs are the bottleneck.
2. 24 OSDs share all the work. Each rep3 write fans out to 3 of the 24 OSDs. With 1,024 cluster-wide in-flight operations (32 VMs times QD 32), each OSD queue is about 40 to 60 operations deep. Per-OSD CPU then bounds per-OSD throughput.
3. 4 KiB mixed 70/30 random I/O is CPU-heavy. Each small operation has the same accounting cost, a random pattern prevents streaming-write optimisation and mixed I/O prevents batching of reads or writes.

A sequential, larger-block or read-only workload shows a smaller lift, because the OSD does less work per operation.

## Setup behaviour that affects a sweep

### `StorageCluster.spec.resources.osd` is ignored in ODF 4.20 and later

The API accepts a patch of `StorageCluster.spec.resources.osd`, but no OSD pod rolls and `CephCluster.spec.resources.osd` stays empty. The OCS operator removes the OSD key from `spec.resources` before it merges with the profile defaults. In `internal/controller/storagecluster/resources.go`, function `getDaemonResources`:

```go
// Resource specification for osd is handled at the deviceSet level
if name == rookCephv1.ResourcesKeyOSD {
    specified = false
}
```

The override path is `StorageCluster.spec.storageDeviceSets[i].resources`. It feeds `CephCluster.spec.storage.storageClassDeviceSets[i].resources` through `newStorageClassDeviceSets()` and makes Rook roll the OSD pods. The suite functions `apply_tuning_config`, `snapshot_cluster_state` and `restore_cluster_state` use `spec.storageDeviceSets[0].resources`.

### Pod readiness does not show that a pod has the new spec

Rook keeps OSD pods `Ready=True` during the rolling restart, so all 24 pods report Ready while some run the old spec. `wait_for_osd_ready` compares each pod's `.spec.containers[0].resources.requests.{cpu,memory}` with `CephCluster.spec.storage.storageClassDeviceSets[0].resources.requests.{cpu,memory}` and succeeds only when all pods match. The rolling restart of 24 OSDs takes about 3 to 4 minutes.

### The operator takes time to re-derive CephCluster

After a StorageCluster patch, and especially after the override is removed, the OCS operator takes about 30 seconds to re-derive `CephCluster`. In that window `CephCluster.resources` shows the previous value, the pods still run the previous value and the convergence check passes falsely. The restore path once returned success in 6 seconds with the override still active for about 5 minutes. The helper now requires `CephCluster.resources` to stay unchanged for 2 consecutive polls (about 30 seconds) before it trusts the value. A no-op apply therefore takes about 30 seconds longer.

### ROKS managed workers have no MachineConfigPool

`oc get mcp worker` returns NotFound. IBM Cloud manages the workers through its own worker-pool system (the node label `ibm-cloud.kubernetes.io/worker-pool-name=default`). The OpenShift machine config operator is registered but never instantiated. The `cstate-off` variants in `TUNE_CONFIGS` need a MachineConfig with `role: worker`, so they have no effect on ROKS. `wait_for_mcp_updated` returns success at once when `oc get mcp` returns NotFound, which avoids a 30-minute wait. Run the C-state variants on a self-managed OCP cluster such as `szocp`.

### The OSD size must fit next to the VMs

An 8 vCPU and 32 GiB `big-osd` (about 66 percent of host, as in the slide) needs 24 times 8 = 192 vCPU for OSDs plus 32 times 2 = 64 vCPU for VMs, 256 vCPU in total. The cluster has about 240 vCPU allocatable. The 32nd VM stayed Unschedulable for 15 minutes with "Insufficient cpu" and the sweep stopped. At 6 vCPU and 24 GiB the total is 144 plus 64 = 208 vCPU, with about 32 vCPU spare. A larger cluster, or hosts with 128 or more cores, can run 8 vCPU and 64 GiB.

## Reproduce the runs

Authenticate to the cluster, source the project `.env` and confirm `HEALTH_OK`. Then run the two sweeps:

```bash
# Rate-capped
./09-run-tune-sweep.sh \
  --pool rep3-virt \
  --configs default,big-osd \
  --fixed-vms 32 \
  --qd-list 1,32 \
  --rate-iops 500 \
  --latency-sla 5 \
  --auto

# Uncapped
./09-run-tune-sweep.sh \
  --pool rep3-virt \
  --configs default,big-osd \
  --fixed-vms 32 \
  --qd-list 32 \
  --rate-iops 0 \
  --latency-sla 5 \
  --auto
```

Each run takes about 25 to 30 minutes, including OSD apply, workload and restore. An exit trap reverts the cluster on every exit path. Results are in `results/tune-<id>/qd-sweep/rep3-virt/<config>/`. The HTML report is `reports/tune-sweep-rep3-virt-tune-<id>.html`. To target 8 vCPU and 64 GiB OSDs on a larger cluster, edit `TUNE_CONFIGS[big-osd]` in `00-config.sh`.

## Limits of the test

- **Scale.** The slide's claims are at 200 VMs. This test used 32 VMs. The direction of the result holds. The multiplier on another cluster differs.
- **Workload.** 4 KiB mixed 70/30 random I/O is the case where OSD CPU matters most. Sequential or larger-block workloads show a smaller lift. A pure-read workload barely moves.
- **Storage tier.** Only `rep3-virt` was tested. EC pools, CephFS and `rep2` give different magnitudes.
- **C-state lever.** The slide's resources plus `cstate-off` variant cannot run on ROKS managed workers. These numbers match the slide's resources-only variant.
- **Host memory.** The cluster has 384 GiB per host, so the test used 6 vCPU and 24 GiB per OSD instead of 8 vCPU and 64 GiB.
- **SLA.** Neither config meets the 5 ms write p99 SLA at this density. Fewer VMs or more OSDs are needed to meet it.

## What the data supports

1. The override path for per-OSD resources in OCS operator 4.20 and later is `StorageCluster.spec.storageDeviceSets[i].resources`. `spec.resources.osd` is dropped in `getDaemonResources`.
2. At 32 VMs on `rep3-virt` on this hardware, OSD CPU is the main limit on throughput and tail latency for 4 KiB mixed random workloads. Tripling per-OSD CPU raised IOPS and bandwidth 2.89 times, cut write p99 5 times (uncapped) or 1.95 times (rate-capped) and cut read p99 9.4 times (uncapped).
3. The direction of the IBM ROVS result holds on ROKS bare metal. The magnitudes differ because the baselines differ and host capacity limits the OSD size.
4. The suite mechanism works end to end: snapshot, apply, wait for convergence, workload, restore, wait for revert and report.

The data does not show that `big-osd` is the right production size, because that depends on density, workload mix and SLA. It does not show that 8 vCPU and 64 GiB is needed or enough, that the lift scales linearly with VM count or QD, or that ODF 4.20.7 alone is affected. The `getDaemonResources` suppression exists in the OCS operator code at 4.18, 4.19 and main.

## Next steps

- Run `--scale-test` with the `big-osd` config applied to find the VM count where write p99 first passes 5 ms.
- Add `resourceProfile=performance` as a third comparison point (`balanced`, `performance` and `big-osd`).
- Repeat on `szocp`, which has a MachineConfigPool for the `cstate-off` lever and more host memory.
- Run smaller and larger block sizes to find where OSD CPU stops dominating.
- Run the uncapped test with `--qd-list 1,2,4,8,16,32,64` for a full queue-depth curve.

Read [Test iothreads and Ceph settings on ODF](odf-ceph-tuning-followup-2026-06-06.md) for the next tuning test on the `big-osd` base.

## Where these come from

- Repository files `results/tune-20260604-123923/`, `results/tune-20260604-135830/` and the matching `reports/tune-sweep-*.html`. See `evidence/odf-osd-resource-tuning.md`.
- [OCS operator `resources.go`](https://github.com/red-hat-storage/ocs-operator/blob/main/controllers/storagecluster/resources.go)
- [Ceph hardware recommendations](https://docs.ceph.com/en/reef/start/hardware-recommendations/)
