# Regenerate the ROKS and vSAN scale-test comparison

This folder holds verbatim copies of the VMware vSAN ESA scale-test output, so the ROKS and VMware comparison page can be rebuilt without the VMware project.

![Regeneration path. The VMware sister project vcs_storage_test produces ramp files for vSAN ESA raid5-ftt1. This repository keeps them in vsan-reference, reads them with 06-generate-report.sh and writes the comparison HTML page.](../images/vsan-reference.drawio.svg)

[Download the editable diagram](../images/vsan-reference.drawio.svg). Grey labels are the VMware side that produced the data. Bold labels are the parts kept in this repository.

1. Verbatim copy of the sister project output in `vsan-reference/raid5-ftt1`.
2. The script `06-generate-report.sh` with the `--compare-scale` option reads the ROKS and vSAN ramp files.
3. The comparison page `scale-test-roks-vs-vcf-raid5-ftt1.html` is the script output.

[Back to Documentation Index](../../index.md)

## Terms used in this page

- **vSAN ESA (Express Storage Architecture)**: the VMware software-defined storage that pools local NVMe drives on ESXi hosts.
- **RAID-5 with FTT=1**: a vSAN storage policy that stores data as 3 data parts plus 1 parity part. It survives one host failure. FTT means failures to tolerate.
- **Scale test**: a run that adds VMs step by step until write p99 latency passes a limit.
- **p99 latency**: the latency that 99 percent of operations beat.
- **SLA**: the write p99 limit of the scale test. Here it is 5 ms.
- **Rate cap**: the IOPS limit set on each VM. Here it is 500 IOPS per VM.

## What the reference data contains

The VMware sister project `vcs_storage_test` runs the same benchmark method on VMware Cloud Foundation. It writes `ramp.csv` and `ramp-summary.json` in the same layout that this repository writes under `results/scale-test/<pool>/`. The comparison generator therefore reads both without conversion. The source directory in the sister project is `example/scale-test/<pool>/`.

### `raid5-ftt1`

The vSAN ESA RAID-5 storage policy with FTT=1. These are its run settings.

| Setting | Value |
|---------|-------|
| Rate cap | 500 IOPS per VM, the same as the ODF scale test |
| SLA | 5 ms write p99, the same as the ODF scale test |
| Workload | `mixed-70-30-rated.fio`: 70% read, 30% write, 4k, queue depth 32, one job |
| Ramp | Doubling 1, 2, 4, 8, 16, 32, with backfill steps at 21 and 26 VMs |
| Preparation | Sequential 4M prefill write across the test file and a wall-clock start barrier before measurement, as in the ROKS runs |

The result is 21 VMs at capacity with 20,958 IOPS and 4.29 ms write p99. At 26 VMs write p99 is 36.96 ms (breach). At 32 VMs it is 200.28 ms (full saturation).

These files are the VMware re-run at 500 IOPS per VM and a 5 ms SLA, which matches the ODF scale test of the rep3-virt, rep2 and rep1 pools. The comparison page `scale-test-roks-vs-vcf-raid5-ftt1.html` uses these inputs.

### Files

- `ramp.csv` has nine columns: `vm_count,rate_iops,total_read_iops,total_write_iops,total_bw_mbs,avg_p50_ms,avg_p95_ms,max_p99_ms,sla_pass`.
- `ramp-summary.json` has twelve keys: `pool, rate_iops, latency_sla_ms, capacity_vms, total_iops_at_capacity, p99_at_capacity_ms, breach_vms, p99_at_breach_ms, resource_ceiling, steps, run_id, timestamp`. It has no `storage_class` and no `cluster_description`, which the in-repository layout carries. The generator accepts the missing keys.
- `scale-test-report.html` is the sister project's own self-contained Chart.js report. The repository tooling does not read it.

## Step 1: Regenerate the comparison page

The `--compare-scale` option of `06-generate-report.sh` reads the ROKS ramp files for each pool in `--roks` and the vSAN reference directory in `--vsan-ref`. It writes the HTML page named in `--output`.

```bash
./06-generate-report.sh --compare-scale \
  --roks rep3-virt,rep2 \
  --vsan-ref docs/examples/vsan-reference/raid5-ftt1 \
  --output docs/examples/scale-test-roks-vs-vcf-raid5-ftt1.html
```

The `--roks` option resolves each pool name to `results/scale-test/<pool>/ramp.csv` and `results/scale-test/<pool>/ramp-summary.json`. Check that the output file exists and that its table lists the vSAN row with 21 VMs.

## Next steps

Read [Compare ROKS and VMware VCF storage performance for VMs](../roks-vs-vcf-comparison.md) for the results that this data feeds.

## Where these come from

- Repository files `docs/examples/vsan-reference/raid5-ftt1/ramp-summary.json` and `ramp.csv`. See `../evidence/vsan-reference.md`.
- fio: <https://fio.readthedocs.io/en/latest/fio_doc.html>
