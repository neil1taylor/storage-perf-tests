# Run the storage performance test suite on ROKS

Run the storage test suite script by script: set up pools, find file and block storage, run fio in VMs, aggregate results, build reports and clean up.

[Back to Index](../index.md)

This page walks through running the test suite step by step, explaining what each script does and what to expect.

## By the end of this guide you will

- Set up the storage pools and discover file and block storage.
- Run the fio tests and aggregate the results.
- Build reports and clean up the test resources.

![Five bold stages in order: storage pools, discovered file and block storage, test VMs running fio, aggregated results CSV, and reports.](images/running-tests.drawio.svg)

[Download the diagram](images/running-tests.drawio.svg) to open and edit it in draw.io. Bold labels are created in this guide; grey labels already exist.

1. Storage pools (Step 1)
2. File and block storage discovered (Step 2)
3. Test VMs run fio (Step 3)
4. Aggregated results CSV (Step 4)
5. Reports (Step 5)

## Terms used in this guide

- **Run ID**: the name of one test run, such as `perf-<date>-<time>`. Results and reports are stored under it.
- **ODF (OpenShift Data Foundation)**: Red Hat's storage layer for OpenShift. It runs Ceph on the cluster's workers and exposes the storage through StorageClasses.
- **Pool**: a Ceph logical group of data with one protection policy, either replication or erasure coding.
- **fio (Flexible I/O Tester)**: the open-source tool that generates the test I/O and reports IOPS, bandwidth and latency.
- **PVC (PersistentVolumeClaim)**: a request for a volume. Kubernetes creates the volume from the StorageClass the claim names.
- **QD (queue depth)**: the number of I/O requests a test keeps in flight at once.
- **KubeVirt**: the open-source project behind OpenShift Virtualization. It runs virtual machines as pods.
- **`<RUN_ID>`, `<BASELINE_ID>`, `<CANDIDATE_ID>`**: placeholders for run IDs. Replace each with the ID that your own run printed. The baseline is the run you compare against; the candidate is the run you changed.

## Before you begin

1. Ensure all [prerequisites](prerequisites.md) are met
2. Review [configuration](configuration-reference.md) and adjust `00-config.sh` if needed
3. Verify cluster connectivity: `oc get nodes`

## Step 1: Set Up ODF Storage Pools

```bash
./01-setup-storage-pools.sh
```

What it does:
- Creates CephBlockPools in the `openshift-storage` namespace for each RBD pool defined in `ODF_POOLS` (except rep3/rep3-virt/rep3-enc, which use the default ROKS pools)
- Creates CephFilesystems for CephFS pools (except cephfs-rep3, which uses the OOB CephFilesystem)
- Creates corresponding StorageClasses with the `perf-test-sc-` prefix, configured with VM-optimized RBD image features (`exclusive-lock`, `object-map`, `fast-diff`) and `mapOptions: krbd:rxbounce` for RBD pools, or CephFS-specific parameters for CephFS pools
- Waits for each pool to reach `Ready` state (including MDS pod initialization for CephFS pools)
- If `rep3-enc` is in the pool list, creates the `ceph-csi-kms-token` secret in the test namespace (required for encrypted PVC provisioning). See [Encrypted Storage Setup](encrypted-storage-setup.md) for details.

Expected output:
```
[config] Run ID: perf-<date>-<time>
[INFO] Creating CephBlockPool: perf-test-rep2 (replicated, size=2)
[INFO] Creating StorageClass: perf-test-sc-rep2
[INFO] Creating CephBlockPool: perf-test-ec-2-1 (erasurecoded, k=2, m=1)
...
[INFO] All storage pools created successfully
```

**Duration:** 2-5 minutes

Verify:
```bash
oc get cephblockpool -n openshift-storage | grep perf-test
oc get sc | grep perf-test
```

## Step 2: Discover File Storage

```bash
./02-setup-file-storage.sh
```

What it does:
- If `FILE_CSI_DISCOVERY=auto`, discovers all `vpc-file` StorageClasses on the cluster
- If `FILE_CSI_DEDUP=true` (the default), filters out `-metro-`, `-retain-`, `-regional*`, `-eit*`, and `-min-iops*` StorageClass variants (metro/retain produce identical I/O on single-zone clusters; regional SCs require IBM support allowlisting; EIT is unsupported on RHCOS; min-iops is too slow for fio benchmarks)
- If the Pool CSI driver is installed (CRD `filesharepools.storage.ibmcloud.io` exists), creates a FileSharePool and waits for the auto-created StorageClass
- Writes the filtered list to `results/file-storage-classes.txt`
- Falls back to the `FILE_CSI_PROFILES` list if discovery finds nothing

Expected output:
```
[INFO] Discovering IBM Cloud File CSI StorageClasses...
[INFO] Found 17 vpc-file StorageClasses
[INFO] FILE_CSI_DEDUP=true — filtering -metro-, -retain-, and -regional* variants
[INFO] After dedup: 5 unique file storage classes:
[INFO]   ibmc-vpc-file-500-iops
[INFO]   ibmc-vpc-file-1000-iops
...
```

Set `FILE_CSI_DEDUP=false` to include all variants (useful for multi-zone clusters). See [Configuration Reference](configuration-reference.md#why-filter-variants) for the rationale.

**Duration:** A few seconds (up to 5 minutes if Pool CSI FileSharePool is created)

## Step 2b: Discover Block Storage (VSI Clusters)

```bash
./03-setup-block-storage.sh
```

What it does:
- Discovers IBM Cloud Block CSI StorageClasses on VSI clusters
- Filters out `-metro-` and `-retain-` variants when `BLOCK_CSI_DEDUP=true`
- Writes the list to `results/block-storage-classes.txt`
- On bare metal clusters (no Block CSI available), exits cleanly with a log message

**Duration:** A few seconds

**Note:** This step is only needed on VSI clusters. On bare metal clusters, skip it or let it exit cleanly.

## Step 3: Run Tests

This is the main step. Choose one of three modes:

### Full Test Matrix

```bash
./04-run-tests.sh
```

Runs every combination of pools, VM sizes, PVC sizes, concurrency levels, fio profiles, and block sizes. See [Test Matrix Explained](../architecture/test-matrix-explained.md) for details on what this covers.

**Duration:** at least 16 days for the default 4,536 tests run one pool after another (calculated from the fio job files, not measured; the `--dry-run` estimate adds about 60 s of overhead per test, so it is about 19 days). Use `--pool`, `--filter`, `--exclude` or `--parallel` to shorten it, and `--dry-run` to see the estimate for your settings.

### Quick Smoke Test

```bash
./04-run-tests.sh --quick
```

Runs a reduced matrix: small VM only, 150Gi PVC only, concurrency 1 only, 2 profiles (random-rw, sequential-rw), 2 block sizes (4k, 1M).

**Duration:** at least 17 minutes per pool, so 3 to 4 hours or more for all pools

**When to use:** First run on a new cluster to validate everything works before committing to the full matrix.

### Single Pool Test

```bash
./04-run-tests.sh --pool rep3
```

Runs the full matrix but only for one storage pool. Useful for:
- Focused comparison after initial results
- Re-running a pool that had issues
- Testing a newly added pool

**Duration:** at least 27 hours per pool (324 tests; calculated from the fio job files, not measured)

### StorageClass Ranking

```bash
./04-run-tests.sh --rank
```

A purpose-built fast mode for ranking all StorageClasses by performance. Runs 3 standardized tests per pool:

| Test | Profile | Block Size |
|------|---------|------------|
| Random I/O | random-rw | 4k |
| Sequential throughput | sequential-rw | 1M |
| Mixed workload | mixed-70-30 | 4k |

Settings: medium VM (4 vCPU, 8Gi), 150Gi PVC, concurrency=1, 60s runtime. Approximately 8.5 minutes per pool.

**Duration:** ~1 hour for BM clusters (9 pools), ~1.5 hours for VSI clusters (14 pools)

The ranking report (`reports/ranking-{RUN_ID}.html`) includes:
- **Composite score** with weighted normalization (best=100): random IOPS 40%, sequential BW 30%, mixed IOPS 20%, p99 latency 10%
- Per-workload ranking tables with horizontal bar charts
- Latency ranking table
- Gold/silver/bronze highlighting for top 3

`--rank` is mutually exclusive with `--quick` and `--overview`.

### Overview Mode

```bash
./04-run-tests.sh --overview
```

Tests all pools with a broader profile set than `--rank` but smaller matrix than the full run. Useful for an all-pool comparison without committing to the full matrix.

**Duration:** ~2 hours

### Extra StorageClasses

```bash
./04-run-tests.sh --extra-sc my-custom-sc
./04-run-tests.sh --rank --extra-sc sc-1 --extra-sc sc-2
```

Include pre-existing StorageClasses in the test matrix without requiring them to be managed by the setup scripts. Useful for testing custom or third-party StorageClasses alongside auto-discovered ones.

### Dry-Run Preview

```bash
./04-run-tests.sh --dry-run
./04-run-tests.sh --quick --dry-run
./04-run-tests.sh --filter "rep3:*:*:*:random-rw:4k" --dry-run
```

Calculates and prints the test matrix without creating any resources:
- Total permutation count (after filtering, if applied)
- Maximum concurrent VMs and total PVC storage required
- Estimated runtime
- Full list of test permutations

Use this to verify your flags before committing to a long run.

### Filtered Tests

```bash
# Only run random-rw with 4k blocks on rep3
./04-run-tests.sh --filter "rep3:*:*:*:random-rw:4k"

# Run all pools with small VMs and 150Gi PVCs
./04-run-tests.sh --filter "*:small:150Gi:*:*:*"

# Run everything except File CSI pools
./04-run-tests.sh --exclude "ibmc-vpc-file*:*:*:*:*:*"
```

The `--filter` and `--exclude` flags use a 6-field colon-separated pattern: `pool:vm_size:pvc_size:concurrency:profile:block_size`. Use `*` as a wildcard for any field. Give each flag once: if you repeat one, only the last value is used. `--exclude` takes precedence over `--filter`.

### Resuming an Interrupted Run

```bash
./04-run-tests.sh --resume <RUN_ID>
```

Resumes a previously interrupted run by skipping tests that already completed. The test suite writes a checkpoint file (`results/<run-id>.checkpoint`) after each successful test. When resumed, completed tests are loaded from the checkpoint and skipped automatically. See [Interrupting a Test](#interrupting-a-test) below.

### What Happens During a Test Run

VMs are created once per (pool × vm_size × pvc_size × concurrency) group and reused across all fio profile and block size permutations:

1. **fio profile is rendered** — Block size and runtime variables substituted into the `.fio` template
2. **Cloud-init is rendered** — fio job, SSH key, and systemd service assembled into cloud-init YAML
3. **VMs are created** — N VMs (where N = concurrency level) are created via `oc apply`
4. **VMs boot and run fio** — The suite waits for VMs to reach Running state, then waits for the first fio run to complete
5. **Results are collected** — fio JSON output is copied from each VM via `virtctl ssh`
6. **For each remaining (profile × block_size) permutation:**
   - fio job file is replaced in each VM via SSH (`replace_fio_job`)
   - Benchmark service is restarted (`restart_fio_service`)
   - Suite waits for fio to complete, then collects results
7. **VMs are deleted** — All VMs and their PVCs are cleaned up after all permutations in the group

Progress is logged with test numbering:
```
[INFO] ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
[INFO] [rep3] Test <n>/<total>: vm=small pvc=150Gi conc=1 profile=random-rw bs=4k
[INFO] ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

### Monitoring a Running Test

While the test suite runs, you can monitor progress:

```bash
# Watch VMs in the test namespace
oc get vmi -n vm-perf-test -w

# Check test suite logs (in another terminal)
tail -f results/perf-*.log

# View PVCs being created and bound
oc get pvc -n vm-perf-test

# Check Ceph health during tests
oc exec -n openshift-storage $(oc get pods -n openshift-storage -l app=rook-ceph-tools -o name) -- ceph status
```

### Interrupting a Test

Press **Ctrl+C** to stop the test suite. The trap handler will:
1. Delete all VMs with the current run-id label
2. Delete all PVCs with the current run-id label
3. Exit

A second **Ctrl+C** during cleanup exits immediately.

Results collected before the interruption are preserved. A checkpoint file (`results/<run-id>.checkpoint`) records each completed test, so you can resume exactly where you left off:

```bash
./04-run-tests.sh --resume <RUN_ID>
```

Alternatively, re-run with `--pool` to test only the pools you missed.

## Step 4: Aggregate Results

```bash
./05-collect-results.sh
```

What it does:
- Walks the `results/` directory tree
- Parses every fio JSON file using `jq`
- Extracts key metrics (IOPS, bandwidth, average latency, p99 latency) for reads and writes
- Produces an aggregated CSV file in `reports/`

The script logs how many fio JSON files it found and how many are valid. It writes `reports/results-<RUN_ID>.csv` and `reports/summary-<RUN_ID>.csv`, then prints a quick overview of the summary.

**Duration:** A few seconds to a minute, depending on result count.

## Step 5: Generate Reports

```bash
./06-generate-report.sh
```

What it does:
- Reads the aggregated CSV
- Generates three report formats in `reports/`:
  1. **HTML Dashboard** — Interactive Chart.js charts with filter dropdowns
  2. **Markdown Summary** — Text tables with key metrics
  3. **XLSX Workbook** — Excel file with raw data and summary charts (requires `openpyxl`; skipped with a warning if not installed)

The script lists the files it wrote: `reports/report-<RUN_ID>.md`, `reports/report-<RUN_ID>.html` and, when `openpyxl` and the summary CSV are present, `reports/report-<RUN_ID>.xlsx`.

**Duration:** A few seconds.

Open the HTML dashboard in a browser for the best analysis experience. See [Understanding Results](understanding-results.md) for how to read the reports.

### Comparing Two Runs

```bash
./06-generate-report.sh --compare <BASELINE_ID> <CANDIDATE_ID>
```

Generates a comparison HTML dashboard showing the percentage delta between two runs for all metrics. Useful for A/B testing storage configuration changes, firmware updates, or tuning adjustments. See [Understanding Results — Comparison Reports](understanding-results.md#comparison-reports) for details. For the full workflow including prerequisites, interpretation, and typical patterns, see [Comparing Runs](comparing-runs.md).

## Step 6: Cleanup

### VMs and PVCs Only (Default)

```bash
./07-cleanup.sh
```

Removes all VMs, PVCs, and DataVolumes labeled `app=vm-perf-test`. Preserves storage pools and StorageClasses for future test runs.

### Full Cleanup

```bash
./07-cleanup.sh --all
```

Removes everything: VMs, PVCs, custom CephBlockPools, custom StorageClasses, and the test namespace.

### Dry Run

```bash
./07-cleanup.sh --all --dry-run
```

Shows what would be deleted without actually deleting anything. Always run this first if you're unsure.

## Typical Workflows

### First-Time Validation

```bash
./04-run-tests.sh --quick --dry-run  # Preview what will run
./01-setup-storage-pools.sh
./02-setup-file-storage.sh
./04-run-tests.sh --quick            # Quick smoke test first
./05-collect-results.sh
./06-generate-report.sh
# Review results, verify everything works
./07-cleanup.sh                      # Clean VMs only, keep pools
```

### Full Benchmark Run

```bash
./01-setup-storage-pools.sh          # Skip if pools already exist
./02-setup-file-storage.sh
./04-run-tests.sh                    # Full matrix (at least 16 days, one pool after another)
./05-collect-results.sh
./06-generate-report.sh
# Analyze reports
./07-cleanup.sh --all                # Full cleanup when done
```

### Resume After Interruption

```bash
./04-run-tests.sh                    # Interrupted part-way (Ctrl+C)
# ...later...
./04-run-tests.sh --resume <RUN_ID>  # Picks up where it left off
./05-collect-results.sh
./06-generate-report.sh
```

### Focused Pool Comparison

```bash
./04-run-tests.sh --pool rep3
./04-run-tests.sh --pool ec-2-1
./05-collect-results.sh
./06-generate-report.sh
# Compare rep3 vs ec-2-1 in the dashboard
```

### A/B Comparison Across Runs

```bash
# Run 1: baseline
./run-all.sh --quick                 # Run ID: <BASELINE_ID>
# ...make a config change (e.g., tune imageFeatures)...
# Run 2: with changes
./run-all.sh --quick --skip-setup    # Run ID: <CANDIDATE_ID>
# Compare
./06-generate-report.sh --compare <BASELINE_ID> <CANDIDATE_ID>
```

### StorageClass Ranking

```bash
./run-all.sh --rank                      # Rank all pools (~1-1.5h)
./run-all.sh --rank --skip-setup         # Re-rank (pools already exist)
# Open reports/ranking-perf-*.html in browser
```

### Filtered Targeted Test

```bash
# Re-test only random-rw 4k on rep3 and rep2
./04-run-tests.sh --filter "rep3:*:*:*:random-rw:4k"
./04-run-tests.sh --filter "rep2:*:*:*:random-rw:4k"
./05-collect-results.sh
./06-generate-report.sh
```

### Pipeline With Notification

```bash
./run-all.sh --quick --notify https://hooks.slack.com/services/T.../B.../xxx
# Sends a Slack message when the pipeline completes
```

## Next steps

- [Understanding Results](understanding-results.md) — How to read and analyze the output
- [Comparing Runs](comparing-runs.md) — End-to-end comparison workflow
- [Troubleshooting](troubleshooting.md) — What to do when things go wrong
- [Test Matrix Explained](../architecture/test-matrix-explained.md) — Deep dive into the test loop

## Where these come from

- The steps follow the scripts `01-setup-storage-pools.sh` to `07-cleanup.sh` and `run-all.sh` in the test suite files (see [Prepare a ROKS cluster and tools](../guides/prerequisites.md)).
- fio documentation: [https://fio.readthedocs.io/en/latest/fio_doc.html](https://fio.readthedocs.io/en/latest/fio_doc.html)
- Red Hat OpenShift Data Foundation documentation: [https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation)
