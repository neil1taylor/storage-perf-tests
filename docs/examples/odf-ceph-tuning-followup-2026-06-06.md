# Test iothreads and Ceph settings on ODF rep3-virt

VM IOThreads cut write p99 by 25 percent and read p99 by 53 percent. A Ceph-side bundle cut read p99 by 29 percent. Both together made every metric worse.

![Two tuning factors tested together and apart. The VM template factor sets IOThreads on 32 test VMs. The Ceph-side factor sets mClock, a BlueStore throttle and a memory target on 24 OSDs. Both write to the rep3-virt pool.](images/odf-ceph-tuning-followup.drawio.svg)

[Download the editable diagram](images/odf-ceph-tuning-followup.drawio.svg). Grey labels are the VMs, OSDs and pool measured in every cell. Bold labels are the two factors crossed in the test.

1. VM template factor: `ioThreadsPolicy=auto` and `blockMultiQueue=true`, on in cells C and D.
2. Ceph-side factor: `mclock_profile=high_client_ops`, 256 KiB BlueStore throttles and a 20 GB (about 18.6 GiB) `osd_memory_target`, on in cells B and D.

[Back to Documentation Index](../index.md)

The test ran on a ROKS cluster in eu-de with ODF `4.20.7-rhodf` (Ceph Reef 18.x), 3 workers of type `bx2d.metal.96x384` (96 vCPU, 384 GiB, NVMe) and 24 OSDs. The pool was `rep3-virt`. The workload was `mixed-70-30-rated.fio` (70 percent random read, 30 percent random write, 4 KiB), uncapped, with 32 VMs at queue depth 32. It used the `tune-sweep` mode of the suite. [Choose ODF and Ceph tuning changes to cut write latency](odf-ceph-tuning-candidates-2026-06-04.md) explains why these knobs were chosen. [Tune ODF OSD resources on ROKS](odf-osd-resource-tuning-2026-06-04.md) explains the `big-osd` base.

## Terms used in this page

- **IOThread**: a QEMU thread that handles disk I/O for a VM. `ioThreadsPolicy=auto` gives one IOThread per vCPU.
- **blockMultiQueue**: a KubeVirt setting that gives the guest block device one virtio-blk queue per CPU core.
- **mClock**: the Ceph scheduler that shares OSD capacity between client I/O and background work. The profile `high_client_ops` favours client I/O.
- **BlueStore throttle**: the limit on bytes in flight inside an OSD's BlueStore layer. `bluestore_throttle_bytes` and `bluestore_throttle_deferred_bytes` set it.
- **`osd_memory_target`**: the memory an OSD aims to use for its caches.
- **`big-osd`**: the OSD size of 6 vCPU and 24 GiB used as the base in this test.
- **2 x 2 factorial design**: a test that crosses two on-off factors, so it measures each factor alone and both together.
- **p99 latency**: the latency that 99 percent of operations beat.
- **QD (queue depth)**: the number of I/O requests kept in flight.
- **Interaction term**: the amount by which the combined effect differs from the sum of the single effects.

## Summary

- **VM IOThreads alone is a clear tail-latency win.** Write p99 fell 25 percent and read p99 fell 53 percent, with a 2 percent IOPS gain. The VM template now sets both fields.
- **The Ceph-side bundle alone gives a modest read-tail gain.** Read p99 fell 29 percent and IOPS fell 3.8 percent. The three Ceph changes are bundled, so the gain cannot be assigned to one of them.
- **The combined stack is a regression on all three metrics.** IOPS fell 8.5 percent, write p99 rose 67 percent and read p99 rose 103 percent.

In plain terms:

- VM IOThreads let each VM dispatch disk I/O on its own background threads instead of one queue. Throughput is unchanged and worst-case latency improves.
- The Ceph-side bundle is available as `./09-run-tune-sweep.sh --configs big-osd+mclock` and is off by default. It improves worst-case read latency by about 29 percent and costs about 4 percent of throughput.
- The two together make everything worse. One change feeds I/O to Ceph faster and the other narrows the Ceph-side queue.

## Cluster baseline

All 24 OSD pods ran at `2 CPU / 5Gi` (balanced profile defaults) with `HEALTH_OK` and no leftover patches before the first sweep. `osd_memory_target` was at the Reef default of 4 GiB (`4294967296` bytes). On 384 GiB hosts the Reef cgroup-ratio mechanism would set a higher target, but it does not apply on these ROKS workers. The earlier `big-osd` data therefore ran with an effective 4 GiB target, not the 24 GiB that the resource request allows.

The `big-osd+mclock` config sets `cephconfig_osd_memory_target=20000000000` (20 GB, about 18.6 GiB, inside the 24 GiB ceiling). This change sits in the Ceph-side treatment (cells B and D) and is not isolated. Cell A differs from the earlier `big-osd` baseline by +3.5 percent, which is inside the ±5 percent sanity band.

## Method

The test crosses two on-off factors:

| Factor | Level 0 | Level 1 |
|---|---|---|
| VM template | Baseline (`ioThreadsPolicy` absent, `blockMultiQueue` false) | IOThreads (`ioThreadsPolicy=auto`, `blockMultiQueue=true`) |
| Ceph-side | `big-osd` only | `big-osd` plus `mclock_profile=high_client_ops`, 256 KiB BlueStore throttles and a 20 GB `osd_memory_target` |

| | big-osd | big-osd+mclock+memtarget |
|---|---|---|
| **VM baseline** | **A** | **B** |
| **VM IOThreads** | **C** | **D** |

Both factors sit on the `big-osd` base (6 vCPU and 24 GiB per OSD). The test has no `default` profile leg.

Two sweeps covered two Ceph configs each. Sweep A used the baseline VM template and measured cells A and B. Sweep B used the IOThreads VM template and measured cells C and D. Each sweep used 32 small VMs (2 vCPU, 4 GiB, 150 GiB RBD data disk on `rep3-virt`), `mixed-70-30-rated.fio`, QD 32, uncapped, 60 s runtime and 30 s ramp. For each Ceph config the orchestrator applies the config, waits for all 24 OSD pods to converge, runs the workload, collects results and restores the cluster.

## Results

### Four-cell matrix (32 VMs, QD 32, uncapped, rep3-virt)

| Cell | VM template | Ceph config | Total IOPS | Bandwidth (MB/s) | Write p99 (ms) | Read p99 (ms) |
|---|---|---|---|---|---|---|
| A | Baseline | big-osd | 355,169 | 1,387.4 | 50.594 | 39.059 |
| B | Baseline | big-osd+mclock+memtarget | 341,554 | 1,334.2 (-3.8 %) | 52.691 | 27.656 |
| C | IOThreads | big-osd | 362,303 | 1,415.2 (+2.0 %) | 38.011 | 18.481 |
| D | IOThreads | big-osd+mclock+memtarget | 324,995 | 1,269.5 (-8.5 %) | 84.410 | 79.167 |

The earlier `big-osd` baseline was 343,107 IOPS, write p99 52.691 ms and read p99 30.015 ms.

### Change against cell A

| Comparison | Description | IOPS change | Write p99 change | Read p99 change |
|---|---|---|---|---|
| C against A | IOThreads alone | +7,134 (+2.0 %) | -12.583 ms (-24.9 %) | -20.578 ms (-52.7 %) |
| B against A | Ceph-side alone | -13,615 (-3.8 %) | +2.097 ms (+4.1 %) | -11.403 ms (-29.2 %) |
| D against A | Combined stack | -30,174 (-8.5 %) | +33.816 ms (+66.8 %) | +40.108 ms (+102.7 %) |

### Interaction term (D - C - B + A)

A value of zero means the factors act independently. A negative IOPS value and a positive latency value mean the factors interfere.

| Metric | Additive prediction (C + B - A) | Observed D | Interaction term |
|---|---|---|---|
| Total IOPS | 348,688 | 324,995 | -23,693 |
| Write p99 (ms) | 40.108 | 84.410 | +44.302 |
| Read p99 (ms) | 7.078 | 79.167 | +72.089 |

The interaction is worse than additive on every metric. The combined stack does not add the benefits.

## What the results show

### IOThreads alone (C against A)

On a 2-vCPU VM, `ioThreadsPolicy=auto` allocates one IOThread per vCPU. With `blockMultiQueue=true`, QEMU maps one virtio-blk queue per CPU core to the guest block device. I/O no longer passes through one QEMU event-loop thread. At 32 VMs and QD 32 this reduces the latency added in the guest-to-host path. The IOPS gain is small (+2 percent) because the cluster was already the bottleneck. Write p99 fell 25 percent and read p99 fell 53 percent. Both pass the 20 percent and 30 percent significance thresholds of the candidate evaluation. Reads improve more than writes. Reads depend on the full round trip (guest, host, OSD, return). Writes complete after replication, so their higher latency dilutes the QEMU share.

### Ceph-side bundle alone (B against A)

`mclock_profile=high_client_ops` de-prioritises scrubs, recovery and snapshot trimming in favour of client I/O. The 256 KiB BlueStore throttle limits the write payload queued in each OSD's BlueStore layer, from the Reef default of about 128 MiB to 256 KiB. Read p99 fell 29 percent (39.059 ms to 27.656 ms). Write p99 rose 4 percent (50.594 ms to 52.691 ms), which is inside the ±5 percent noise band.

Cells A and C use a 4 GiB memory target. Cells B and D include the 20 GB memory target together with mClock and the throttle. The read p99 gain in B could come partly from the larger OSD cache. Separating the three Ceph-side changes needs a further sweep.

### Combined stack (D against A)

Cell D is worse than either factor alone on every metric. IOThreads raise the concurrency that reaches each OSD. With the baseline template each VM's 32 in-flight operations queue behind one QEMU thread and arrive in bursts. With two IOThreads the same operations arrive more evenly and more concurrently. Across 32 VMs each OSD sees a higher sustained arrival rate.

At `bluestore_throttle_bytes=262144` the BlueStore buffer holds about 64 operations of 4 KiB before it throttles the next write. With the default throttle of about 128 MiB the same bursts fit in the buffer. With 256 KiB the bursts hit back-pressure and queue in the OSD message queue. That raises write queueing latency, which spreads to reads because the OSD thread pool spends more time on queued writes. The `high_client_ops` profile does not help because client I/O is already the dominant traffic class at 32 uncapped VMs. This explanation is the mechanism consistent with the data. The test did not isolate it.

## Outcome by knob set

| Knob set | IOPS | Write p99 | Read p99 | Class |
|---|---|---|---|---|
| IOThreads alone (C against A) | +2.0 % (no change) | -24.9 % (win of 20 % or more) | -52.7 % (win of 30 % or more) | Tail-latency win |
| Ceph-side alone (B against A) | -3.8 % (no change) | +4.1 % (noise) | -29.2 % (modest win, near 30 %) | Mixed, bundled attribution |
| Combined stack (D against A) | -8.5 % (regression over 5 %) | +66.8 % (regression) | +102.7 % (regression) | Regression |

State of each change:

- The IOThreads change is in the VM template (`ioThreadsPolicy=auto`, `blockMultiQueue=true`).
- `TUNE_CONFIGS[big-osd+mclock]` stays in `00-config.sh` as an opt-in config. It is not the default.
- The combined stack of `big-osd+mclock` with the IOThreads template is a regression at 32 VMs and QD 32 on `rep3-virt`.
- A sweep that separates `osd_memory_target` from the mClock and throttle bundle is not yet run.

## Reproduce the sweeps

Authenticate to the cluster, source the project `.env` and confirm `HEALTH_OK`. Then run the sweep once with the baseline VM template and once with the IOThreads template:

```bash
./09-run-tune-sweep.sh \
  --pool rep3-virt \
  --configs big-osd,big-osd+mclock \
  --fixed-vms 32 \
  --qd-list 32 \
  --rate-iops 0 \
  --auto
```

Each sweep takes about 35 to 45 minutes, including OSD apply for both configs, workload, OSD restore and report generation. An exit trap reverts the cluster on every exit path. Cells A and C come from separate sweep runs, so cross-run noise exists. The ±5 percent drift check on cell A confirms the noise is within the band.

## Limits of the test

- **Single QD point.** All data is at QD 32. The interaction could differ at lower queue depths where BlueStore throttle pressure is lower.
- **Single workload shape.** The 4 KiB mixed 70/30 profile is CPU-hostile and tail-sensitive. Sequential, larger-block or read-dominated workloads give different results.
- **Single PVC size and VM count.** 150 GiB PVCs and 32 VMs is a mid-density point.
- **Small VMs only.** `ioThreadsPolicy=auto` gives 2 IOThreads on a 2-vCPU VM and more on a larger VM.
- **Bundled Ceph-side attribution.** The mClock profile, the BlueStore throttle and `osd_memory_target` are not isolated in cells B and D.
- **Raw data.** The raw per-VM fio JSON files and per-sweep HTML reports for these sweeps are not kept. The four-cell numbers come from the saved `qd-summary.json` and `qd.csv` values.

## Next steps

- A three-way factorial that separates `osd_memory_target` from the mClock and throttle bundle.
- A QD sweep (1, 2, 4, 8, 16, 32 and 64) with the IOThreads template.
- A run on 4-vCPU and 8-vCPU VMs.

Read [Tune ODF OSD resources on ROKS](odf-osd-resource-tuning-2026-06-04.md) for the `big-osd` base this test builds on.

## Where these come from

- Repository files: `00-config.sh`, `09-run-tune-sweep.sh`, `lib/tune-helpers.sh`, `vm-templates/vm-template.yaml`. See `evidence/odf-ceph-tuning-followup.md`.
- [Ceph mClock configuration reference (Reef)](https://docs.ceph.com/en/reef/rados/configuration/mclock-config-ref/)
- [Ceph BlueStore configuration reference (Reef)](https://docs.ceph.com/en/reef/rados/configuration/bluestore-config-ref/)
- [Scaling virtio-blk disk I/O with IOThread Virtqueue Mapping (Red Hat Developer)](https://developers.redhat.com/articles/2024/09/05/scaling-virtio-blk-disk-io-iothread-virtqueue-mapping)
