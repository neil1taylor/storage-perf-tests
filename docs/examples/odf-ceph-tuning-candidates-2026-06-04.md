# Choose ODF and Ceph tuning changes to cut write latency

Three managed-ODF paths apply tuning changes without operator reverts. Candidate changes are ranked by expected effect on 4 KiB random write p99 on ROKS.

![Three places a tuning change can be applied. The VM template, the StorageCluster cephConfig field and a sibling StorageClass each change the test VMs, the 24 OSDs or the rep3-virt pool.](images/odf-ceph-tuning-candidates.drawio.svg)

[Download the editable diagram](images/odf-ceph-tuning-candidates.drawio.svg). Grey labels are the VMs, OSDs and pool that the paths change. Bold labels are the three paths.

1. VM template (Path B): changes apply on the next VM creation.
2. StorageCluster `cephConfig` (Path A): the operator merges the keys and Ceph applies them live.
3. Sibling StorageClass (Path C): StorageClass parameters cannot change after creation, so a new class is needed.

[Back to Documentation Index](../index.md)

The cluster is a ROKS cluster in eu-de with ODF `4.20.7-rhodf` (Ceph Reef 18.x) and the workload `mixed-70-30-rated.fio` (4 KiB random, 70/30 read/write) on `rep3-virt`. The companion page [Tune ODF OSD resources on ROKS](odf-osd-resource-tuning-2026-06-04.md) shows what OSD resources alone achieve: 2.89 times the IOPS. Write p99 still sits at 53 ms at 32 VMs and queue depth 32, against a 5 ms target. This page lists the next candidates and the paths that reach the cluster. The candidates are untested here, except where [Test iothreads and Ceph settings on ODF](odf-ceph-tuning-followup-2026-06-06.md) reports a result.

## Terms used in this page

- **OSD (object storage daemon)**: the Ceph process that stores data on one drive.
- **BlueStore**: the Ceph storage engine that writes to the drive.
- **mClock**: the Ceph scheduler that shares OSD capacity between client I/O and background work such as recovery and scrubs.
- **IOThread**: a QEMU thread that handles disk I/O for a VM.
- **virtio-blk**: the paravirtualized block device that gives a VM its disk.
- **krbd**: the Linux kernel RBD client that maps a Ceph volume as a block device on the node.
- **StorageCluster**: the ODF custom resource that sets how ODF configures Ceph.
- **p99 latency**: the latency that 99 percent of operations beat.
- **QD (queue depth)**: the number of I/O requests kept in flight.

## Safe injection paths on managed ODF

Three mechanisms reach the cluster without the OCS operator reverting them.

**Path A: `StorageCluster.spec.managedResources.cephCluster.cephConfig`.** This field maps a Ceph daemon section (`osd`, `mon`, `mgr`) to key-value settings. The OCS operator builds its base Ceph configuration and merges the user keys on top, so the user value wins for each key. The merge is in `getCephClusterCephConfig` in `internal/controller/storagecluster/cephcluster.go`.

- It survives operator reconciles, so `reconcileStrategy: ignore` is not needed.
- Ceph applies most settings live through its configuration database, with no OSD pod restart.
- Removing the key from the StorageCluster restores the defaults.
- The `tune-helpers.sh` snapshot pattern can capture and restore the field in the same way as `storageDeviceSets[i].resources`.
- The legacy `rook-config-override` ConfigMap needs `managedResources.cephConfig.reconcileStrategy: ignore` and daemon pod restarts, so Path A is the lower-effort route.

**Path B: `vm-templates/vm-template.yaml`.** The KubeVirt domain spec changes on the next VM creation. It needs no ODF coordination.

**Path C: a new StorageClass with changed `parameters` or `mapOptions`.** StorageClass parameters cannot change after creation. A change needs a sibling class such as `ocs-storagecluster-ceph-rbd-tuned`, new PVCs and a new run. It is a separate experiment from Paths A and B.

## Top three candidates by expected effect

### 1. KubeVirt `ioThreadsPolicy: auto` and `blockMultiQueue: true`

Path B. The current VM template uses `bus: virtio` for the data disk and sets neither field. By default KubeVirt runs one shared QEMU IOThread for all disks of a VM, with one virtio-blk queue per device. At 32 VMs and QD 32, 1,024 in-flight requests pass through 32 single-threaded dispatch paths before they reach Ceph. Red Hat Developer benchmarks showed virtio-blk IOPS scaling linearly with IOThread count up to 4. A 2-vCPU VM with `ioThreadsPolicy: auto` gets 2 IOThreads.

```yaml
spec:
  template:
    spec:
      domain:
        ioThreadsPolicy: auto          # domain level
        devices:
          blockMultiQueue: true        # devices level
          disks:
            - name: datadisk
              disk:
                bus: virtio            # blockMultiQueue needs virtio
```

- Risk: low. `auto` places the IOThread away from vCPU threads. Confirm the scheduling on the worker.
- Expected effect: less queueing on the VM side and a shorter write tail before any Ceph change.
- Reversal: remove the two fields and rebuild the VMs.

### 2. mClock `high_client_ops` and an NVMe-sized BlueStore throttle

Path A. Reef defaults to the mClock scheduler with the `balanced` profile, which splits the reservation 50/50 between client I/O and recovery or scrub work. At high client QD, background work can cut in front of client I/O, which appears as periodic tail-latency spikes. The profile `high_client_ops` shifts the reservation to 60/40 for client operations. The NVMe throttle values `bluestore_throttle_bytes` and `bluestore_throttle_deferred_bytes` at 256 KiB replace the HDD-shaped Reef default of about 40 MiB and keep the mClock scheduling window shallow.

```yaml
# StorageCluster.spec.managedResources.cephCluster.cephConfig
osd:
  osd_mclock_profile: "high_client_ops"
  bluestore_throttle_bytes: "262144"
  bluestore_throttle_deferred_bytes: "262144"
```

- Risk: medium. A tighter throttle creates back-pressure, so bursty workloads can lose some aggregate throughput. Applying to one OSD first with `ceph config set osd.0 ...` gives a check.
- Expected effect: tighter write p99 with a mild effect on aggregate throughput.
- Reversal: `ceph config rm` or remove the key from `cephConfig`. Reef re-derives the defaults.

### 3. `osd_memory_target`, verified before changing

Path A. The OCS operator derives `osd_memory_target` from the OSD pod cgroup limit multiplied by `osd_memory_target_cgroup_limit_ratio` (0.8 for `balanced`, 0.6 for `performance`). For the `big-osd` pod limit of 24 GiB the target would be about 19 GiB, against the Reef default of 4 GiB. Check the value first:

```bash
oc -n openshift-storage exec deploy/rook-ceph-tools -- \
  ceph tell osd.0 config get osd_memory_target
```

A value near `20000000000` means the cgroup ratio already applies. The Reef default of 4 GiB means it does not. In that case set it explicitly:

```yaml
osd:
  osd_memory_target: "20000000000"   # 20 GB, below the 24 GiB cgroup limit
```

- Risk: low while the value stays 15 to 20 percent under the pod memory limit, which avoids out-of-memory kills during recovery.
- Expected effect: the ceph.io Reef benchmarks describe it as the most effective BlueStore parameter for NVMe. It lowers read tail latency and raises IOPS on cache-hot data. It gives no extra gain where the cgroup ratio already applies.

The follow-up test found the target at the Reef default of 4 GiB, so the cgroup ratio did not apply on those ROKS workers. See [Test iothreads and Ceph settings on ODF](odf-ceph-tuning-followup-2026-06-06.md).

## Adjacent levers

- **`mapOptions: "krbd:rxbounce,queue_depth=1024"` (Path C).** The kernel RBD driver default queue depth per device is 128. At 32 VMs and QD 32, a shared RBD client queue can clip the depth before Ceph sees it. A queue depth of 1024 removes the ceiling. It needs a sibling StorageClass, new PVCs and a new run.
- **A fourth worker node.** Eight more OSDs (32 in total) cut the queue depth per OSD by 25 percent at the same density. This is scale-out, not tuning.
- **Two OSDs per NVMe drive.** A Reef finding (ceph.io, 2023) reports a better p99 on high-density NVMe with enough CPU per OSD, because each OSD queue stays shallower. It re-creates the OSDs, so it fits a dedicated test cluster only.

## Levers that do not work on ROKS

- **Multus dual network (separate public and cluster Ceph networks).** The OCS operator schema supports `StorageCluster.spec.network` with Multus selectors. ROKS workers do not expose a secondary NIC to OpenShift. The bonded interface is the only one visible. A dedicated cluster-internal NIC on `bx2d.metal` needs an IBM support ticket.
- **MachineConfig `kernelArguments` (C-state off, governor performance).** ROKS managed workers have no MachineConfigPool. IBM Cloud owns the worker lifecycle. The `cstate-off` and `big-osd+cstate-off` variants in `TUNE_CONFIGS` have no effect on ROKS. They work on self-managed clusters.

## Settings with no expected effect

| Setting | Reason |
|---|---|
| `bluestore_cache_size_ssd`, `bluestore_cache_kv_ratio`, `bluestore_cache_meta_ratio` | `bluestore_cache_autotune` (on by default) overrides them. Tune `osd_memory_target` instead |
| `osd_op_num_shards_ssd`, `osd_op_num_threads_per_shard_ssd` | Already at the Reef SSD defaults (8 shards, 2 threads per shard). More burns CPU. The Ceph mClock docs note that fewer shards improve scheduling accuracy |
| `osd_async_recovery_min_cost` | Applies to PG recovery, not client I/O |
| `rocksdb_cache_size` | Managed by autotune. Tune `osd_memory_target` |
| `compressionMode` on `rep3-virt` | 4 KiB random VM data has almost no compressible content. The CPU cost exceeds the gain and hurts p99 |
| `rbd_cache=true` | A librbd user-space setting. It has no effect on the krbd mounter |
| `disk.cache: writeback` in KubeVirt | The host page cache hides write latency, which misleads a benchmark |
| CephFS settings (`mds` heap, `mds_cache_memory_limit`) | The benchmark targets RBD |
| `bluestore_prefer_deferred_size_hdd` | HDD only. The OCS operator already sets it to 0 on this cluster |

## Test plan for the candidates

### Phase 0: verify and instrument

1. Confirm a clean baseline: `HEALTH_OK`, profile `balanced`, no `storageDeviceSets[0].resources` override and 24 OSDs at 2 CPU and 5Gi.
2. Run the `osd_memory_target` check from candidate 3 and record the value. It decides whether candidate 3 applies.

### Phase 1: VM template change

1. Add `ioThreadsPolicy: auto` and `devices.blockMultiQueue: true` to `vm-templates/vm-template.yaml`.
2. Run the same 32 VMs at QD 32 uncapped against the stored `default` baseline in a new run ID and compare with `06 --compare-tuning`.
3. The expected result is higher aggregate IOPS and lower write p99 with no Ceph change.

### Phase 2: mClock and throttle

This phase needs the `cephconfig_*` key family in `TUNE_CONFIGS`:

```bash
TUNE_CONFIGS[mclock-highclient]='cephconfig_osd_mclock_profile=high_client_ops cephconfig_bluestore_throttle_bytes=262144 cephconfig_bluestore_throttle_deferred_bytes=262144 cstate=on'
```

1. `apply_tuning_config` patches `StorageCluster.spec.managedResources.cephCluster.cephConfig`. `snapshot_cluster_state` captures it and `restore_cluster_state` reverts it.
2. `ceph config dump` confirms that the override applied live, with no OSD restart.
3. Run on top of the `big-osd` resources, so the configs are `default`, `big-osd` and `big-osd+mclock-highclient`.

### Phase 3: combine

After Phases 1 and 2 are known individually, test the combined stack of VM template change, `big-osd`, mClock profile and throttle. A sub-additive result is recorded as such. A super-additive result is the headline.

Out of scope: a StorageClass with `queue_depth=1024`, a fourth worker, and anything under "Levers that do not work on ROKS" or "Settings with no expected effect".

### Suite changes the plan needs

- Extend `lib/tune-helpers.sh` to parse a `cephconfig_*` key family in `TUNE_CONFIGS`.
- Add a fourth mutation step to `apply_tuning_config` for `cephConfig`.
- Capture `cephConfig` in `snapshot_cluster_state` with a jq one-liner, like `deviceset_resources`.
- Restore it in `restore_cluster_state`: remove the path if the snapshot field was empty, otherwise set it back.
- Add a helper `wait_for_ceph_config_applied <key> <expected>` that polls `ceph config dump` until the override propagates (about 10 s).

### Open questions

1. The current `osd_memory_target`: it decides whether candidate 3 is already in effect.
2. Whether to stack on `big-osd` (three configs) or on the `default` baseline (two configs). Stacking shows whether the knobs add to the tuned base. The default baseline isolates each knob.
3. The cluster time budget: each 32-VM sweep takes about 25 minutes for two configs and about 38 minutes for three. The full plan takes about 2 to 3 hours.

## Next steps

Read [Test iothreads and Ceph settings on ODF](odf-ceph-tuning-followup-2026-06-06.md) for the results of candidates 1, 2 and 3.

## Where these come from

- [Ceph mClock configuration reference (Reef)](https://docs.ceph.com/en/reef/rados/configuration/mclock-config-ref/)
- [Ceph BlueStore configuration reference (Reef)](https://docs.ceph.com/en/reef/rados/configuration/bluestore-config-ref/)
- [Ceph Reef: 1 or 2 OSDs per NVMe (ceph.io blog)](https://ceph.io/en/news/blog/2023/reef-osds-per-nvme/)
- [Scaling virtio-blk disk I/O with IOThread Virtqueue Mapping (Red Hat Developer)](https://developers.redhat.com/articles/2024/09/05/scaling-virtio-blk-disk-io-iothread-virtqueue-mapping)
- [OCS operator `cephcluster.go` source](https://github.com/red-hat-storage/ocs-operator/blob/main/controllers/storagecluster/cephcluster.go)
- Repository files: `lib/tune-helpers.sh`, `vm-templates/vm-template.yaml`. See `evidence/odf-ceph-tuning-candidates.md`.
