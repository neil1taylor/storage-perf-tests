# Evidence: Understand how fio measures storage performance

## parameters
- **Statement:** Parameter meanings (`ioengine`, `bs`, `iodepth`, `numjobs`, `runtime`, `ramp_time`, `size`, `direct`, `group_reporting`, `time_based`).
- **Source:** fio documentation; values used by the suite from `00-config.sh` lines 185-188 and the `[global]` blocks of `fio-profiles/*.fio` (`ioengine=libaio`, `direct=1`).

## profiles
- **Statement:** The suite tests six profiles.
- **Source:** `FIO_PROFILES` in `00-config.sh` lines 211-218.

## json
- **Statement:** fio JSON output fields.
- **Source:** fio documentation; parsed by `parse_fio_json_to_csv` in `lib/report-helpers.sh`.

## Gaps
- The example fio JSON and job-file blocks were kept from the earlier text; not re-run for this rewrite.
