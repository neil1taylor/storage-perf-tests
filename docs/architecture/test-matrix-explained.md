# Count and filter the storage test suite's test matrix

The matrix has six dimensions: pool, VM size, PVC size, concurrency, fio profile and block size. See how VMs are reused, counts add up and modes shrink the run.

[Back to Index](../index.md)

This page explains the 6-dimensional test matrix at the core of `04-run-tests.sh` — what it iterates, how VMs are reused, how permutations are counted, and how quick mode reduces the matrix.

![The six matrix dimensions as two rows: pool, VM size, PVC size and concurrency form the outer loop that creates VMs; fio profile and block size form the inner loop that reuses them.](images/test-matrix-explained.drawio.svg)

[Download the editable diagram](images/test-matrix-explained.drawio.svg) to open and change it in draw.io. Every label is bold and numbered because this page explains each part; nothing is grey because the page shows no earlier context.

1. Storage pool (dimension 1)
2. VM size (dimension 2)
3. PVC size (dimension 3)
4. Concurrency (dimension 4)
5. VMs created once per group
6. fio profile (dimension 5)
7. Block size (dimension 6)
8. Results for each permutation

## Terms used in this page

- **Permutation**: One test: a fixed value for each of the six dimensions.
- **Outer loop**: Dimensions 1 to 4. Each combination creates a VM group once.
- **Inner loop**: Dimensions 5 and 6. Each combination runs fio in the VMs that already exist.
- **Fixed block-size profile**: A profile whose jobs set their own block sizes (`db-oltp`, `app-server`, `data-pipeline`). Its block-size value is `native` and it runs once.
- **Concurrency**: The number of VMs that run fio at the same time against one pool.
- **Checkpoint**: A file that records completed tests so `--resume` can skip them.
- **Run ID**: The unique name of one run, formatted `perf-YYYYMMDD-HHMMSS`.

## The Six Dimensions

The test suite iterates across six dimensions. VMs are created once per outer-loop group (dimensions 1-4) and **reused** across the inner dimensions (5-6) via SSH fio job replacement:

```
for pool in storage_pools:                    # Dimension 1 ─┐
  for vm_size in vm_sizes:                    # Dimension 2  │ Outer loop:
    for pvc_size in pvc_sizes:                # Dimension 3  │ VMs created once
      for concurrency in concurrency_levels:  # Dimension 4 ─┘
        create VMs, wait for Running
        for profile in fio_profiles:          # Dimension 5 ─┐ Inner loop:
          for block_size in block_sizes:      # Dimension 6 ─┘ VMs reused
            replace fio job via SSH, restart service, wait, collect
        delete VMs
```

The first (profile × block_size) permutation in each group runs via cloud-init (baked into the VM at creation). Subsequent permutations replace the fio job file via `replace_fio_job()` and restart the benchmark service via `restart_fio_service()`, avoiding redundant VM provisioning, boot, and package installation.

### Dimension Details

| # | Dimension | Default Values | Count | Purpose |
|---|-----------|---------------|-------|---------|
| 1 | **Storage Pool** | rep3, rep3-virt, rep3-enc, cephfs-rep3, rep2, rep1, cephfs-rep2, ec-2-1, ec-3-1, ec-2-2, ec-4-2, + File CSI + Block CSI + Pool CSI | 11 ODF plus the CSI pools found | Compare storage backends |
| 2 | **VM Size** | small (2/4Gi), medium (4/8Gi), large (8/16Gi) | 3 | Measure CPU/memory impact on I/O |
| 3 | **PVC Size** | 150Gi, 500Gi, 1000Gi | 3 | Measure volume size impact on I/O |
| 4 | **Concurrency** | 1, 5, 10 VMs | 3 | Measure contention and scalability |
| 5 | **fio Profile** | sequential-rw, random-rw, mixed-70-30, db-oltp, app-server, data-pipeline | 6 | Different workload patterns |
| 6 | **Block Size** | 4k, 64k, 1M | 3 | Different I/O operation sizes |

## Fixed Block-Size Profiles

Not all profiles use the block-size loop. Three profiles — `db-oltp`, `app-server`, and `data-pipeline` — define per-job block sizes within their fio files (e.g., db-oltp uses 8k for data pages and 4k for point queries).

For these profiles:
- The block-size dimension is set to `"native"` (a single iteration)
- The block sizes in the .fio file are used as-is
- The `${BLOCK_SIZE}` placeholder is not used

This is tracked in the `FIO_FIXED_BS_PROFILES` array in `00-config.sh`.

### Impact on Permutation Count

The total test count is not simply the product of all dimensions. It accounts for fixed-BS profiles:

```
Total = pools × vm_sizes × pvc_sizes × concurrency × (
  variable_bs_profiles × block_sizes + fixed_bs_profiles × 1
)
```

The ODF list in `00-config.sh` has 11 pools. The CSI pools depend on the StorageClasses the cluster has. As an example, take 14 pools:

```
Variable-BS: 3 profiles × 3 block sizes = 9
Fixed-BS:    3 profiles × 1              = 3
Per combo:   9 + 3 = 12

Total = 14 pools × 3 vm_sizes × 3 pvc_sizes × 3 concurrency × 12
      = 14 × 3 × 3 × 3 × 12
      = 4,536 test permutations
```

With the 11 ODF pools only: 11 × 3 × 3 × 3 × 12 = 3,564 permutations.

**Note:** ec-3-1 and ec-2-2 (need 4 hosts) and ec-4-2 (needs 6 hosts) are included in the config but automatically skipped on clusters with fewer OSD hosts. CephFS pools (`cephfs-rep2`) may also be skipped if the ODF version limits to one CephFilesystem per cluster. The actual pool count depends on your cluster topology.

## Quick Mode

The `--quick` flag reduces the matrix for fast validation:

| Dimension | Full | Quick |
|-----------|------|-------|
| VM Sizes | small, medium, large | small only |
| PVC Sizes | 150Gi, 500Gi, 1000Gi | 150Gi only |
| Concurrency | 1, 5, 10 | 1 only |
| Block Sizes | 4k, 64k, 1M | 4k, 1M only |
| fio Profiles | all 6 | random-rw, sequential-rw only |

Quick mode with 12 pools:

```
Variable-BS: 2 profiles × 2 block sizes = 4
Fixed-BS:    0 profiles × 1              = 0
Per combo:   4

Total = 12 × 1 × 1 × 1 × 4 = 48 permutations
```

This reduces runtime from days to hours while still testing the key dimensions (pool comparison, IOPS vs throughput).

## Rank Mode

The `--rank` flag runs a purpose-built fast matrix for StorageClass ranking:

| Dimension | Values |
|-----------|--------|
| VM Sizes | medium only |
| PVC Sizes | 150Gi only |
| Concurrency | 1 only |
| fio Profiles | random-rw, sequential-rw, mixed-70-30 |
| Block Sizes | 4k (random-rw, mixed), 1M (sequential-rw) |
| fio Runtime | 60s (reduced from default 120s) |

Rank mode with 14 pools:

```
3 tests per pool × 14 pools = 42 permutations
~8.5 minutes per pool → ~1-1.5 hours total
```

The ranking report is generated automatically and includes composite scores, per-workload rankings, and latency analysis. `--rank` is mutually exclusive with `--quick` and `--overview`.

## Single-Pool Mode

The `--pool <name>` flag tests only one storage pool:

```bash
./04-run-tests.sh --pool rep3
```

With full matrix: 1 × 3 × 3 × 3 × 12 = 324 permutations.
With quick mode: 1 × 1 × 1 × 1 × 4 = 4 permutations.

## Filtered Mode

The `--filter` and `--exclude` flags allow fine-grained test selection using a 6-field colon-separated pattern: `pool:vm_size:pvc_size:concurrency:profile:block_size`. Use `*` as a wildcard.

```bash
# Only random-rw with 4k on rep3
./04-run-tests.sh --filter "rep3:*:*:*:random-rw:4k"

# All pools, small VMs only
./04-run-tests.sh --filter "*:small:*:*:*:*"

# Everything except File CSI
./04-run-tests.sh --exclude "ibmc-vpc-file*:*:*:*:*:*"

# Combine: small VMs except db-oltp
./04-run-tests.sh --filter "*:small:*:*:*:*" --exclude "*:*:*:*:db-oltp:*"
```

Both flags can be specified multiple times. `--exclude` takes precedence over `--filter`. When `--filter` is specified, only matching tests run; when only `--exclude` is specified, all tests except matches run.

Filtered tests still respect the group lifecycle — VMs are created only if at least one permutation in the group passes the filter. If all permutations in a group are filtered out, the group is skipped entirely.

## Dry-Run Mode

The `--dry-run` flag calculates and prints the test matrix without creating any Kubernetes resources:

```bash
./04-run-tests.sh --dry-run
./04-run-tests.sh --quick --filter "rep3:*:*:*:*:*" --dry-run
```

Output includes:
- Total permutation count (after filtering)
- Maximum concurrent VMs at any point
- Total PVC storage required
- Estimated runtime
- List of all test permutations

Combine with `--filter`, `--exclude`, `--quick`, or `--resume` to preview exactly what would run.

## Group Lifecycle (VM Reuse)

VMs are created once per outer-loop group and reused across all (profile × block_size) permutations:

```
Group start (pool × vm_size × pvc_size × concurrency):
  Step 1: Render fio profile (first permutation)
    ├── Read fio-profiles/<profile>.fio
    ├── Substitute ${RUNTIME}, ${RAMP_TIME}, ${IODEPTH}, etc.
    └── If variable-BS profile, substitute ${BLOCK_SIZE}

  Step 2: Render cloud-init
    ├── Read cloud-init/fio-runner.yaml
    ├── Substitute __VM_NAME__, __TEST_DIR__, __SSH_PUB_KEY__, etc.
    └── Embed rendered fio job content (indented for YAML)

  Step 3: Create VMs (N = concurrency level)
    ├── Names: perf-<pool>-<size>-<pvc>-c<conc>-<i> (no profile/bs)
    ├── Render VM template, create cloud-init Secret, oc apply
    └── All VMs created before waiting

  Step 4: Wait for VMs to start
    ├── Poll each VMI for Running state
    ├── Timeout: VM_READY_TIMEOUT (default 600s)
    └── On timeout: log error, clean up, skip entire group

  Step 5: Wait for fio to complete (first run via cloud-init)
    ├── Poll perf-test.service status via virtctl ssh
    ├── Handles active/inactive/failed states (RemainAfterExit=yes)
    ├── Timeout: FIO_COMPLETION_TIMEOUT (default 1800s)
    └── Uses associative array to track per-VM completion

  Step 6: Collect results
    ├── virtctl ssh → cat /opt/perf-test/results/*.json
    ├── Saved to results/<pool>/<vmsize>/<pvcsize>/<concurrency>/<profile>/<blocksize>/
    └── Also collects system info (lscpu, free, lsblk)

  For each subsequent (profile × block_size) permutation:
    Step 7: Render fio profile (same as Step 1)
    Step 8: Replace fio job in each VM via SSH
      ├── replace_fio_job() encodes content as base64
      └── Writes to /opt/perf-test/fio-job.fio via sudo tee
    Step 9: Restart fio service in each VM
      ├── restart_fio_service() cleans old test data and results
      └── Stops service, resets failed state, starts with --no-block
    Step 10: Wait for fio to complete (same as Step 5)
    Step 11: Collect results (same as Step 6)

  Step 12: Cleanup (once, after all permutations)
    ├── Delete all VMs (parallel, in background)
    ├── Delete data PVCs, root disk PVCs, DataVolumes
    ├── Wait for all deletions to complete
    └── 5-second pause to let storage settle
```

## Result Directory Structure

Results are organized hierarchically matching the test dimensions:

```
results/
├── rep3/
│   ├── small/
│   │   ├── 150Gi/
│   │   │   ├── 1/
│   │   │   │   ├── sequential-rw/
│   │   │   │   │   ├── 4k/
│   │   │   │   │   │   └── perf-rep3-small-150gi-c1-1-fio.json
│   │   │   │   │   ├── 64k/
│   │   │   │   │   └── 1M/
│   │   │   │   ├── random-rw/
│   │   │   │   ├── mixed-70-30/
│   │   │   │   ├── db-oltp/
│   │   │   │   │   └── native/
│   │   │   │   │       └── perf-rep3-small-150gi-c1-1-fio.json
│   │   │   │   ├── app-server/
│   │   │   │   └── data-pipeline/
│   │   │   ├── 5/
│   │   │   │   └── ...  (5 JSON files per test — one per VM)
│   │   │   └── 10/
│   │   ├── 500Gi/
│   │   └── 1000Gi/
│   ├── medium/
│   └── large/
├── rep2/
├── ec-2-1/
└── ...
```

## Checkpoint / Resume

The test suite writes a checkpoint file after each successful test:

```
results/<run-id>.checkpoint
```

Each line contains a test key in the format `pool:vm_size:pvc_size:concurrency:profile:block_size`. To resume an interrupted run:

```bash
./04-run-tests.sh --resume <run-id>
```

Resume behavior:
- Loads the checkpoint file and marks all listed tests as completed
- For each VM group, checks if ALL permutations are already complete — if so, skips the group entirely (no VM creation)
- For partially complete groups, creates VMs and skips only the completed permutations
- New results are appended to the same checkpoint file

Use `--dry-run` with `--resume` to preview what would still need to run.

## Interruption Handling

If the test suite is interrupted (Ctrl+C or SIGTERM):

1. The trap handler fires (`cleanup_on_exit`)
2. All VMs with the current run-id label are deleted (`--wait=false` for speed)
3. All PVCs with the current run-id label are deleted
4. The script exits

A second Ctrl+C during cleanup exits immediately.

Results collected before the interruption are preserved in the `results/` directory. The checkpoint file records all completed tests, enabling `--resume` to pick up where you left off.

## Next steps

- [fio Profiles Reference](fio-profiles-reference.md) — What each profile tests
- [Parallel Execution](parallel-execution.md) — Running multiple pools concurrently
- [Project Architecture](project-architecture.md) — Overall design and libraries
- [Running Tests](../guides/running-tests.md) — Practical guide to execution

## Where these come from

- Repository files: `00-config.sh` (`VM_SIZES`, `PVC_SIZES`, `CONCURRENCY_LEVELS`, `FIO_PROFILES`, `FIO_BLOCK_SIZES`, `FIO_FIXED_BS_PROFILES`, `ODF_POOLS`), `04-run-tests.sh` (mode overrides), `lib/vm-helpers.sh`, `CLAUDE.md` (rank-mode duration estimate)
- [fio documentation](https://fio.readthedocs.io/en/latest/fio_doc.html)
