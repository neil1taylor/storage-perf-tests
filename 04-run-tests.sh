#!/usr/bin/env bash
# =============================================================================
# 04-run-tests.sh — Main orchestrator for VM storage performance tests
#
# Runs the full test matrix:
#   storage_pools × vm_sizes × pvc_sizes × concurrency × fio_profiles × block_sizes
#
# VMs are created once per (pool × vm_size × pvc_size × concurrency) group and
# reused across fio_profile × block_size permutations — fio job files are replaced
# via SSH and the benchmark service restarted, avoiding redundant VM lifecycle.
#
# Usage:
#   ./04-run-tests.sh                    # Full matrix
#   ./04-run-tests.sh --pool rep3        # Single pool
#   ./04-run-tests.sh --quick            # Quick smoke test (1 size, 1 concurrency)
#   ./04-run-tests.sh --overview         # All-pool comparison (~2 hours)
#   ./04-run-tests.sh --parallel         # Run pools in parallel (auto-scaled)
#   ./04-run-tests.sh --parallel 3       # Run 3 pools in parallel
# =============================================================================
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/00-config.sh"
source "${SCRIPT_DIR}/lib/vm-helpers.sh"
source "${SCRIPT_DIR}/lib/wait-helpers.sh"

# ---------------------------------------------------------------------------
# Parse CLI args
# ---------------------------------------------------------------------------
FILTER_POOL=""
QUICK_MODE=false
OVERVIEW_MODE=false
RANK_MODE=false
SCALE_TEST_MODE=false
QD_SWEEP_MODE=false
FIXED_VMS=""
QD_LIST=""
TUNE_CFG_NAME="untagged"
SCALE_RATE_IOPS_CLI=""
SCALE_LATENCY_SLA_CLI=""
PARALLEL_POOLS=1
RESUME_RUN_ID=""
DRY_RUN=false
FILTER_PATTERNS=()
EXCLUDE_PATTERNS=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --pool)     FILTER_POOL="$2"; shift 2 ;;
    --quick)    QUICK_MODE=true; shift ;;
    --overview) OVERVIEW_MODE=true; shift ;;
    --rank)     RANK_MODE=true; shift ;;
    --parallel)
      if [[ $# -gt 1 ]] && [[ "$2" =~ ^[0-9]+$ ]]; then
        PARALLEL_POOLS="$2"; shift 2
      else
        PARALLEL_POOLS="auto"; shift
      fi
      ;;
    --resume)   RESUME_RUN_ID="$2"; shift 2 ;;
    --dry-run)  DRY_RUN=true; shift ;;
    --filter)   [[ -n "$2" ]] && FILTER_PATTERNS+=("$2"); shift 2 ;;
    --exclude)  [[ -n "$2" ]] && EXCLUDE_PATTERNS+=("$2"); shift 2 ;;
    --extra-sc) EXTRA_STORAGE_CLASSES+=("$2"); shift 2 ;;
    --scale-test)    SCALE_TEST_MODE=true; shift ;;
    --qd-sweep)      QD_SWEEP_MODE=true; shift ;;
    --fixed-vms)     FIXED_VMS="$2"; shift 2 ;;
    --qd-list)       QD_LIST="$2"; shift 2 ;;
    --tune-cfg-name) TUNE_CFG_NAME="$2"; shift 2 ;;
    --rate-iops)     SCALE_RATE_IOPS_CLI="$2"; shift 2 ;;
    --latency-sla)   SCALE_LATENCY_SLA_CLI="$2"; shift 2 ;;
    --help)
      echo "Usage: $0 [--pool <name>] [--quick] [--overview] [--rank] [--scale-test --pool <name> [--rate-iops N] [--latency-sla N]] [--parallel [N]]"
      echo "         [--qd-sweep --pool <name> [--fixed-vms N] [--qd-list QDs] [--rate-iops N] [--latency-sla N] [--tune-cfg-name NAME]]"
      echo "         [--resume <run-id>] [--dry-run] [--filter <pattern>] [--exclude <pattern>]"
      echo "         [--extra-sc <name>]"
      echo "  --pool <name>        Test only a specific storage pool"
      echo "  --quick              Quick mode: small VM, 150Gi PVC, concurrency=1 only"
      echo "  --overview           Overview mode: 2 tests/pool (random 4k + sequential 1M) across all pools"
      echo "  --rank               Rank mode: 3 tests/pool (random 4k + sequential 1M + mixed 4k), 60s runtime"
      echo "  --scale-test         Auto-ramp: double VMs until p99 latency breaches SLA (requires --pool)"
      echo "  --qd-sweep           QD-sweep: fix VM count, sweep queue depths (requires --pool)"
      echo "  --fixed-vms <N>      Number of VMs to hold fixed during qd-sweep (default: \${TUNE_FIXED_VMS})"
      echo "  --qd-list <QDs>      Comma-separated queue depths to sweep, e.g. 1,2,4,8,16,32 (default: \${TUNE_QD_LIST})"
      echo "  --tune-cfg-name <n>  Label for this tuning configuration, used in output paths (default: untagged)"
      echo "  --rate-iops <N>      Per-VM IOPS cap for scale-test / qd-sweep (default: ${SCALE_RATE_IOPS})"
      echo "  --latency-sla <ms>   p99 latency SLA in ms for scale-test / qd-sweep (default: ${SCALE_LATENCY_SLA_MS})"
      echo "  --parallel [N]       Run pools in parallel (auto-scale to cluster capacity, or specify N)"
      echo "  --resume <id>        Resume an interrupted run, skipping completed tests"
      echo "  --dry-run            Preview test matrix without creating any resources"
      echo "  --filter <pat>       Only run tests matching pattern (pool:size:pvc:conc:profile:bs, * = wildcard; repeatable)"
      echo "  --exclude <pat>      Skip tests matching pattern (same format as --filter; repeatable)"
      echo "  --extra-sc <sc>      Include a pre-existing StorageClass in the test matrix (repeatable)"
      exit 0
      ;;
    *) echo "Unknown option: $1"; exit 1 ;;
  esac
done

# Mutual exclusivity guard
_mode_count=0
[[ "${QUICK_MODE}" == true ]] && ((_mode_count += 1))
[[ "${OVERVIEW_MODE}" == true ]] && ((_mode_count += 1))
[[ "${RANK_MODE}" == true ]] && ((_mode_count += 1))
[[ "${SCALE_TEST_MODE}" == true ]] && ((_mode_count += 1))
[[ "${QD_SWEEP_MODE}" == true ]] && ((_mode_count += 1))
if [[ ${_mode_count} -gt 1 ]]; then
  echo "Error: --quick, --overview, --rank, --scale-test, and --qd-sweep are mutually exclusive" >&2
  exit 1
fi

if [[ "${SCALE_TEST_MODE}" == true ]]; then
  if [[ -z "${FILTER_POOL}" ]]; then
    echo "Error: --scale-test requires --pool <name>" >&2
    exit 1
  fi
  # Apply CLI overrides to config defaults
  [[ -n "${SCALE_RATE_IOPS_CLI}" ]] && SCALE_RATE_IOPS="${SCALE_RATE_IOPS_CLI}"
  [[ -n "${SCALE_LATENCY_SLA_CLI}" ]] && SCALE_LATENCY_SLA_MS="${SCALE_LATENCY_SLA_CLI}"
fi

if [[ "${QD_SWEEP_MODE}" == true ]]; then
  if [[ -z "${FILTER_POOL}" ]]; then
    echo "Error: --qd-sweep requires --pool <name>" >&2
    exit 1
  fi
  # Apply defaults from TUNE_* config vars, then allow CLI rate/sla overrides
  : "${FIXED_VMS:=${TUNE_FIXED_VMS}}"
  : "${QD_LIST:=${TUNE_QD_LIST}}"
  RATE_IOPS="${TUNE_RATE_IOPS}"
  LATENCY_SLA="${TUNE_LATENCY_SLA_MS}"
  [[ -n "${SCALE_RATE_IOPS_CLI}" ]] && RATE_IOPS="${SCALE_RATE_IOPS_CLI}"
  [[ -n "${SCALE_LATENCY_SLA_CLI}" ]] && LATENCY_SLA="${SCALE_LATENCY_SLA_CLI}"
fi

# Override for quick mode
if [[ "${QUICK_MODE}" == true ]]; then
  VM_SIZES=("small:2:4Gi")
  PVC_SIZES=("150Gi")
  CONCURRENCY_LEVELS=(1)
  FIO_BLOCK_SIZES=("4k" "1M")
  FIO_PROFILES=("random-rw" "sequential-rw")
  log_info "Quick mode enabled — reduced test matrix"
fi

# Override for overview mode
if [[ "${OVERVIEW_MODE}" == true ]]; then
  VM_SIZES=("small:2:4Gi")
  PVC_SIZES=("150Gi")
  CONCURRENCY_LEVELS=(1)
  FIO_BLOCK_SIZES=("4k" "1M")
  FIO_PROFILES=("random-rw" "sequential-rw")
  log_info "Overview mode enabled — 2 tests per pool (random-rw/4k + sequential-rw/1M)"
fi

# Override for rank mode
if [[ "${RANK_MODE}" == true ]]; then
  VM_SIZES=("medium:4:8Gi")
  PVC_SIZES=("150Gi")
  CONCURRENCY_LEVELS=(1)
  FIO_BLOCK_SIZES=("4k" "1M")
  FIO_PROFILES=("random-rw" "sequential-rw" "mixed-70-30")
  FIO_RUNTIME=60
  log_info "Rank mode enabled — 3 tests per pool (random-rw/4k + sequential-rw/1M + mixed-70-30/4k), 60s runtime"
fi

# ===========================================================================
# Scale-test auto-ramp mode
#
# Progressively doubles VM count until p99 latency breaches the SLA, then
# backfills linearly to find the precise capacity ceiling.
#
# Requires --pool. Uses mixed-70-30-rated.fio at configured rate_iops.
# ===========================================================================
if [[ "${SCALE_TEST_MODE}" == true ]]; then
  mkdir -p "${RESULTS_DIR}" "${REPORTS_DIR}"
  ensure_ssh_key
  source "${SCRIPT_DIR}/lib/report-helpers.sh"

  # Signal handler — clean up VMs on Ctrl+C (scale-test exits before the main trap)
  cleanup_scale_test() {
    trap 'exit 130' INT TERM
    log_warn "Interrupted — cleaning up scale-test VMs..."
    kill $(jobs -rp) 2>/dev/null || true
    wait 2>/dev/null || true
    oc delete vm -n "${TEST_NAMESPACE}" -l "app=vm-perf-test,perf-test/run-id=${RUN_ID}" --wait=false 2>/dev/null || true
    oc delete secret -n "${TEST_NAMESPACE}" -l "perf-test/run-id=${RUN_ID}" --wait=false 2>/dev/null || true
    oc delete pvc -n "${TEST_NAMESPACE}" -l "perf-test/run-id=${RUN_ID}" --wait=false 2>/dev/null || true
    exit 130
  }
  trap cleanup_scale_test INT TERM

  pool_name="${FILTER_POOL}"
  sc_name=$(get_storage_class_for_pool "${pool_name}")
  rate_iops="${SCALE_RATE_IOPS}"
  sla_ms="${SCALE_LATENCY_SLA_MS}"
  max_vms="${SCALE_MAX_VMS}"

  scale_results_dir="${RESULTS_DIR}/scale-test/${pool_name}"
  ramp_csv="${scale_results_dir}/ramp.csv"
  ramp_summary="${scale_results_dir}/ramp-summary.json"
  mkdir -p "${scale_results_dir}"

  # ─── Extract aggregated metrics from a step's results → CSV line ───
  extract_step_metrics() {
    local step_dir="$1"
    local vm_count="$2"
    local rate_iops="$3"
    local sla_ms="$4"

    local total_read_iops=0 total_write_iops=0 total_bw_kib=0
    local max_p99_ns=0 sum_p50_ns=0 sum_p95_ns=0
    local file_count=0

    while read -r json_file; do
      local stats
      stats=$(jq -r '[
        (.jobs[0].read.iops // 0 | floor),
        (.jobs[0].write.iops // 0 | floor),
        ((.jobs[0].read.bw_bytes // 0) + (.jobs[0].write.bw_bytes // 0) | floor),
        (.jobs[0].write.clat_ns.percentile["50.000000"] // 0 | floor),
        (.jobs[0].write.clat_ns.percentile["95.000000"] // 0 | floor),
        (.jobs[0].write.clat_ns.percentile["99.000000"] // 0 | floor)
      ] | @tsv' "${json_file}" 2>/dev/null || echo "0	0	0	0	0	0")

      # jq returns "" (not the fallback) when input is a 0-byte file; backfill zeros so
      # the arithmetic below doesn't blow up on empty operands.
      [[ -z "${stats}" ]] && stats=$'0\t0\t0\t0\t0\t0'

      IFS=$'\t' read -r r_iops w_iops bw_bytes p50_ns p95_ns p99_ns <<< "${stats}"
      total_read_iops=$(( total_read_iops + ${r_iops%.*} ))
      total_write_iops=$(( total_write_iops + ${w_iops%.*} ))
      total_bw_kib=$(( total_bw_kib + ${bw_bytes%.*} / 1024 ))
      sum_p50_ns=$(( sum_p50_ns + ${p50_ns%.*} ))
      sum_p95_ns=$(( sum_p95_ns + ${p95_ns%.*} ))
      if [[ "${p99_ns%.*}" -gt "${max_p99_ns}" ]]; then
        max_p99_ns="${p99_ns%.*}"
      fi
      ((file_count += 1))
    done < <(find "${step_dir}" -name "*-fio.json" -type f)

    if [[ "${file_count}" -eq 0 ]]; then
      echo "${vm_count},${rate_iops},0,0,0,0,0,0,false"
      return
    fi

    local avg_p50_ms avg_p95_ms max_p99_ms total_bw_mbs sla_pass
    avg_p50_ms=$(echo "${sum_p50_ns} ${file_count}" | awk '{printf "%.2f", $1 / $2 / 1000000}')
    avg_p95_ms=$(echo "${sum_p95_ns} ${file_count}" | awk '{printf "%.2f", $1 / $2 / 1000000}')
    max_p99_ms=$(echo "${max_p99_ns}" | awk '{printf "%.2f", $1 / 1000000}')
    total_bw_mbs=$(echo "${total_bw_kib}" | awk '{printf "%.2f", $1 / 1024}')

    sla_pass="true"
    if (( $(echo "${max_p99_ms} ${sla_ms}" | awk '{print ($1 > $2)}') )); then
      sla_pass="false"
    fi

    echo "${vm_count},${rate_iops},${total_read_iops},${total_write_iops},${total_bw_mbs},${avg_p50_ms},${avg_p95_ms},${max_p99_ms},${sla_pass}"
  }

  # ─── Capture Ceph + network diagnostics for the current step ───
  # Called after fio completes, before VM teardown. Output lands in
  # step-NNN-vms/diagnostics/. All failures degrade gracefully — never aborts.
  capture_scale_diagnostics() {
    local step_dir="$1"
    local pool_name="$2"
    local sc_name="$3"
    shift 3
    local -a vm_names=("$@")

    local diag_dir="${step_dir}/diagnostics"
    mkdir -p "${diag_dir}"

    local tools_pod ceph_pool
    tools_pod=$(oc get pod -n "${ODF_NAMESPACE}" -l app=rook-ceph-tools \
      -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || true)
    ceph_pool=$(oc get sc "${sc_name}" -o jsonpath='{.parameters.pool}' 2>/dev/null || true)
    [[ -z "${ceph_pool}" ]] && \
      ceph_pool=$(oc get sc "${sc_name}" -o jsonpath='{.parameters.dataPool}' 2>/dev/null || true)

    log_info "[ramp] Capturing diagnostics → step-$(printf '%03d' ${#vm_names[@]})-vms/diagnostics/ (tools_pod=${tools_pod:-none}, pool=${ceph_pool:-?})"

    # 1. K8s placement snapshot (foreground — feeds worker-list discovery)
    {
      echo "=== VMI ==="
      oc get vmi -n "${TEST_NAMESPACE}" -l app=vm-perf-test -o wide 2>&1
      echo ""
      echo "=== virt-launcher pods ==="
      oc get pods -n "${TEST_NAMESPACE}" -l kubevirt.io=virt-launcher -o wide 2>&1
      echo ""
      echo "=== PVCs ==="
      oc get pvc -n "${TEST_NAMESPACE}" -l app=vm-perf-test 2>&1
    } > "${diag_dir}/k8s-placement.txt" 2>&1

    # 2. Ceph state (parallel exec into tools pod)
    if [[ -n "${tools_pod}" ]]; then
      oc exec -n "${ODF_NAMESPACE}" "${tools_pod}" -- ceph -s            > "${diag_dir}/ceph-status.txt"   2>&1 &
      oc exec -n "${ODF_NAMESPACE}" "${tools_pod}" -- ceph health detail > "${diag_dir}/ceph-health.txt"   2>&1 &
      oc exec -n "${ODF_NAMESPACE}" "${tools_pod}" -- ceph osd df tree   > "${diag_dir}/ceph-osd-df.txt"   2>&1 &
      oc exec -n "${ODF_NAMESPACE}" "${tools_pod}" -- ceph osd perf      > "${diag_dir}/ceph-osd-perf.txt" 2>&1 &
      if [[ -n "${ceph_pool}" ]]; then
        oc exec -n "${ODF_NAMESPACE}" "${tools_pod}" -- \
          ceph pg ls-by-pool "${ceph_pool}" > "${diag_dir}/ceph-pg-by-pool.txt" 2>&1 &
      fi
    else
      echo "rook-ceph-tools pod not found in ${ODF_NAMESPACE}" > "${diag_dir}/ceph-unavailable.txt"
    fi

    # 3. VM → PVC → PV → RBD image → primary OSD mapping
    if [[ -n "${tools_pod}" && -n "${ceph_pool}" ]]; then
      {
        # Pass 1: collect (vm, node, pvc, pv, image) using kubectl — fast
        local -a rows=()
        rows+=("vm_name,worker_node,pvc_name,pv_name,rbd_image,primary_osd,acting_set")
        local -a images=()
        local -a img_to_vm=()
        for vm in "${vm_names[@]}"; do
          local pvc="${vm}-data" node pv image
          node=$(oc get vmi "${vm}" -n "${TEST_NAMESPACE}" -o jsonpath='{.status.nodeName}' 2>/dev/null || echo "")
          pv=$(oc get pvc "${pvc}" -n "${TEST_NAMESPACE}" -o jsonpath='{.spec.volumeName}' 2>/dev/null || echo "")
          image=""
          if [[ -n "${pv}" ]]; then
            image=$(oc get pv "${pv}" -o jsonpath='{.spec.csi.volumeAttributes.imageName}' 2>/dev/null || echo "")
          fi
          if [[ -n "${image}" ]]; then
            images+=("${image}")
            img_to_vm+=("${vm}|${node}|${pvc}|${pv}|${image}")
          else
            rows+=("${vm},${node},${pvc},${pv},,,")
          fi
        done

        # Pass 2: one tools-pod exec resolves all images → OSD primary/acting.
        # For each image, get block_name_prefix from rbd info, then map the first
        # data object (.0000000000000000) to its PG/OSD set. Output one line per
        # image: <image>|<primary>|<acting>
        if [[ "${#images[@]}" -gt 0 ]]; then
          local script
          # acting set commas are replaced with ; so the CSV stays 7 columns.
          script=$(printf 'set +e; for img in %s; do prefix=$(rbd info %s/$img --format json 2>/dev/null | jq -r .block_name_prefix); if [[ -n "$prefix" && "$prefix" != "null" ]]; then m=$(ceph osd map %s ${prefix}.0000000000000000 2>/dev/null); primary=$(echo "$m" | grep -oE "acting \\(\\[[0-9,]+\\], p[0-9]+\\)" | grep -oE "p[0-9]+" | tr -d p); acting=$(echo "$m" | grep -oE "acting \\(\\[[0-9,]+\\]" | grep -oE "[0-9,]+" | tr "," ";"); echo "$img|${primary:-?}|${acting:-?}"; else echo "$img|?|?"; fi; done' \
            "${images[*]}" "${ceph_pool}" "${ceph_pool}")
          local map_output
          map_output=$(oc exec -n "${ODF_NAMESPACE}" "${tools_pod}" -- bash -c "${script}" 2>/dev/null || true)

          # Index map_output by image for join
          declare -A osd_map
          while IFS='|' read -r img primary acting; do
            [[ -n "${img}" ]] && osd_map["${img}"]="${primary}|${acting}"
          done <<< "${map_output}"

          for entry in "${img_to_vm[@]}"; do
            IFS='|' read -r vm node pvc pv image <<< "${entry}"
            local osd_info="${osd_map[${image}]:-?|?}"
            local primary="${osd_info%|*}" acting="${osd_info#*|}"
            rows+=("${vm},${node},${pvc},${pv},${image},${primary},${acting}")
          done
        fi

        printf '%s\n' "${rows[@]}"
      } > "${diag_dir}/vm-rbd-osd-map.csv" 2>"${diag_dir}/vm-rbd-osd-map.err" &
    fi

    # 4. Network counters per unique worker node (parallel via oc debug)
    local -a workers=()
    readarray -t workers < <(
      oc get vmi -n "${TEST_NAMESPACE}" -l app=vm-perf-test \
        -o jsonpath='{range .items[*]}{.status.nodeName}{"\n"}{end}' 2>/dev/null \
        | sort -u | grep . || true
    )
    for w in "${workers[@]}"; do
      {
        timeout 60 oc debug node/"${w}" -q -- chroot /host bash -c '
          echo "=== ip -s -h link ==="
          ip -s -h link 2>/dev/null
          echo ""
          echo "=== nstat -a ==="
          nstat -a 2>/dev/null | grep -E "^(Tcp|Ip)" || true
          echo ""
          echo "=== ss -s ==="
          ss -s 2>/dev/null
        ' > "${diag_dir}/network-${w}.txt" 2>&1 || \
          echo "oc debug node/${w} failed or timed out" >> "${diag_dir}/network-${w}.txt"
      } &
    done

    wait
    log_info "[ramp] Diagnostics captured (${#vm_names[@]} VMs, ${#workers[@]} workers, $(ls -1 "${diag_dir}" 2>/dev/null | wc -l | tr -d ' ') files)"
  }

  # ─── Run one ramp step: create N VMs, run fio, collect, delete ───
  run_ramp_step() {
    local pool_name="$1"
    local sc_name="$2"
    local vm_count="$3"
    local rate_iops="$4"
    local step_results_dir="$5"

    mkdir -p "${step_results_dir}"

    # Save and override fio params
    local saved_iodepth="${FIO_IODEPTH}" saved_numjobs="${FIO_NUMJOBS}"
    local saved_filesize="${FIO_TEST_FILE_SIZE}" saved_rate_iops="${FIO_RATE_IOPS}"
    local saved_fio_start_epoch="${FIO_START_EPOCH:-0}"
    FIO_IODEPTH=32
    FIO_NUMJOBS=1
    FIO_TEST_FILE_SIZE=10G
    FIO_RATE_IOPS="${rate_iops}"

    # Synchronized measurement start: all VMs in this step wait until this
    # epoch before launching fio, eliminating first-mover penalty from boot +
    # prefill variance. Budget: VM boot (~60s) + prefill (~30-60s for 10G) +
    # buffer (~30s) = ~180s headroom from step start.
    export FIO_START_EPOCH=$(( $(date +%s) + SCALE_SYNC_BARRIER_SECS ))
    log_info "[ramp] Sync barrier: fio measurement starts at epoch ${FIO_START_EPOCH} (+${SCALE_SYNC_BARRIER_SECS}s)"

    local profile_path="${SCRIPT_DIR}/fio-profiles/mixed-70-30-rated.fio"
    local rendered_fio
    rendered_fio=$(render_fio_profile "${profile_path}" "4k")

    local cloud_init_content
    cloud_init_content=$(render_cloud_init \
      "${SCRIPT_DIR}/cloud-init/fio-runner.yaml" \
      "${rendered_fio}" \
      "scale-vm" \
      "/mnt/data")

    # Create VMs in batches
    local -a vm_names=()
    local vm_create_failed=false
    local batch_count=0

    for ((i=1; i<=vm_count; i++)); do
      local vm_name="scale-${pool_name}-c${vm_count}-${i}"
      vm_name="${vm_name,,}"
      vm_name="${vm_name//[^a-z0-9-]/-}"
      vm_name="${vm_name:0:63}"
      vm_name="${vm_name%-}"
      vm_names+=("${vm_name}")

      create_test_vm \
        "${vm_name}" "${sc_name}" "150Gi" "2" "4Gi" \
        "${cloud_init_content}" "${pool_name}" "small" \
        "${SCRIPT_DIR}/vm-templates/vm-template.yaml" || {
          log_error "[ramp] Failed to create VM ${vm_name}"
          vm_create_failed=true
          break
        }

      ((batch_count += 1))
      if (( batch_count >= SCALE_VM_BATCH_SIZE )); then
        log_info "[ramp] Batch ${i}/${vm_count} submitted, pausing..."
        sleep 5
        batch_count=0
      fi
    done

    # On create failure, clean up and signal caller
    if [[ "${vm_create_failed}" == "true" ]]; then
      log_error "[ramp] VM creation failed at ${#vm_names[@]}/${vm_count} — cleaning up"
      for vm in "${vm_names[@]}"; do delete_test_vm "${vm}" & done
      wait
      FIO_IODEPTH="${saved_iodepth}"; FIO_NUMJOBS="${saved_numjobs}"
      FIO_TEST_FILE_SIZE="${saved_filesize}"; FIO_RATE_IOPS="${saved_rate_iops}"; FIO_START_EPOCH="${saved_fio_start_epoch}"
      return 1
    fi

    log_info "[ramp] All ${vm_count} VMs submitted, waiting for Running..."
    if ! wait_for_all_vms_running "${vm_names[@]}"; then
      log_error "[ramp] Not all VMs started — cleaning up"
      for vm in "${vm_names[@]}"; do delete_test_vm "${vm}" & done
      wait
      FIO_IODEPTH="${saved_iodepth}"; FIO_NUMJOBS="${saved_numjobs}"
      FIO_TEST_FILE_SIZE="${saved_filesize}"; FIO_RATE_IOPS="${saved_rate_iops}"; FIO_START_EPOCH="${saved_fio_start_epoch}"
      return 1
    fi

    # Wait for fio
    if ! wait_for_all_fio_complete "${vm_names[@]}"; then
      log_warn "[ramp] Some fio tests did not complete"
    fi

    # Capture diagnostics in background (parallel with result collection so we
    # don't add wall time; both must finish before we tear down VMs).
    capture_scale_diagnostics "${step_results_dir}" "${pool_name}" "${sc_name}" "${vm_names[@]}" &
    local diag_pid=$!

    # Collect results
    log_info "[ramp] Collecting results from ${vm_count} VMs..."
    local -a collect_pids=()
    for vm in "${vm_names[@]}"; do
      collect_vm_results "${vm}" "${step_results_dir}" &
      collect_pids+=($!)
    done
    for pid in "${collect_pids[@]}"; do wait "${pid}" || true; done
    wait "${diag_pid}" 2>/dev/null || true

    # Cleanup VMs
    log_info "[ramp] Cleaning up ${vm_count} VMs..."
    for vm in "${vm_names[@]}"; do delete_test_vm "${vm}" & done
    wait

    # Restore fio params
    FIO_IODEPTH="${saved_iodepth}"; FIO_NUMJOBS="${saved_numjobs}"
    FIO_TEST_FILE_SIZE="${saved_filesize}"; FIO_RATE_IOPS="${saved_rate_iops}"; FIO_START_EPOCH="${saved_fio_start_epoch}"
    return 0
  }

  # ─── Dry-run ───
  if [[ "${DRY_RUN}" == true ]]; then
    log_info ""
    log_info "=== DRY RUN — Scale Test Auto-Ramp Preview ==="
    log_info ""
    log_info "Pool:          ${pool_name} (sc: ${sc_name})"
    log_info "Rate IOPS:     ${rate_iops} per VM"
    log_info "Latency SLA:   p99 < ${sla_ms}ms"
    log_info "Max VMs:       ${max_vms}"
    log_info "fio profile:   mixed-70-30-rated, 4k, QD32, numjobs=1, 10G"
    log_info "VM spec:       small (2 vCPU, 4Gi), 150Gi PVC"
    log_info "VM batch size: ${SCALE_VM_BATCH_SIZE}"
    log_info ""
    log_info "Phase 1 (doubling): 1, 2, 4, 8, 16, 32, 64, 128, 256 VMs"
    log_info "Phase 2 (backfill): linear steps between last pass and first fail"
    log_info ""
    log_info "Each step: create VMs → run fio (${FIO_RUNTIME}s + ${FIO_RAMP_TIME}s ramp) → collect p99 → delete VMs"
    log_info "Estimated time per step: ~$(( FIO_RUNTIME + FIO_RAMP_TIME + 120 ))s + VM boot/clone time"
    log_info ""
    log_info "No resources will be created (dry run)."
    exit 0
  fi

  # ─── Phase 1: Doubling ───
  log_info ""
  log_info "=========================================="
  log_info "Scale Test Auto-Ramp: ${pool_name}"
  log_info "Rate: ${rate_iops} IOPS/VM | SLA: p99 < ${sla_ms}ms"
  log_info "=========================================="

  suite_start_time=$(date +%s)

  # CSV header
  echo "vm_count,rate_iops,total_read_iops,total_write_iops,total_bw_mbs,avg_p50_ms,avg_p95_ms,max_p99_ms,sla_pass" > "${ramp_csv}"

  last_pass_count=0
  first_fail_count=0
  resource_ceiling=false
  # SCALE_PHASE1_START: skip ahead to this VM count for phase-1 doubling. Useful
  # when re-running to pin a ceiling after earlier steps already passed. Default 1.
  vm_count="${SCALE_PHASE1_START:-1}"

  log_info ""
  log_info "--- Phase 1: Doubling ---"

  while [[ ${vm_count} -le ${max_vms} ]]; do
    step_start_time=$(date +%s)
    step_dir="${scale_results_dir}/step-$(printf '%03d' ${vm_count})-vms"

    log_info ""
    log_info "=== Ramp Step: ${vm_count} VMs (rate_iops=${rate_iops}) ==="

    if ! run_ramp_step "${pool_name}" "${sc_name}" "${vm_count}" "${rate_iops}" "${step_dir}"; then
      log_warn "[ramp] Resource ceiling hit at ${vm_count} VMs"
      first_fail_count="${vm_count}"
      resource_ceiling=true
      break
    fi

    # Extract metrics and append to CSV
    metrics_line=$(extract_step_metrics "${step_dir}" "${vm_count}" "${rate_iops}" "${sla_ms}")
    echo "${metrics_line}" >> "${ramp_csv}"

    step_p99_ms=$(echo "${metrics_line}" | awk -F',' '{print $8}')
    sla_pass=$(echo "${metrics_line}" | awk -F',' '{print $9}')

    step_elapsed=$(( $(date +%s) - step_start_time ))
    log_info "[ramp] ${vm_count} VMs: p99=${step_p99_ms}ms (SLA=${sla_ms}ms) → ${sla_pass} [$(_format_duration ${step_elapsed})]"

    if [[ "${sla_pass}" == "false" ]]; then
      first_fail_count="${vm_count}"
      break
    fi

    last_pass_count="${vm_count}"
    vm_count=$(( vm_count * 2 ))
  done

  # Handle no-breach case
  if [[ ${first_fail_count} -eq 0 ]]; then
    log_info ""
    log_info "[ramp] No SLA breach through ${last_pass_count} VMs — backend not saturated at ${rate_iops} IOPS/VM"
  fi

  # ─── Phase 2: Linear Backfill ───
  if [[ ${first_fail_count} -gt 0 && ${last_pass_count} -gt 0 ]]; then
    gap=$(( first_fail_count - last_pass_count ))
    step_size=$(( gap / 4 ))
    [[ ${step_size} -lt 1 ]] && step_size=1

    if [[ ${gap} -gt 1 ]]; then
      log_info ""
      log_info "--- Phase 2: Backfill (${last_pass_count}..${first_fail_count}, step=${step_size}) ---"

      vm_count=$(( last_pass_count + step_size ))
      while [[ ${vm_count} -lt ${first_fail_count} ]]; do
        step_start_time=$(date +%s)
        step_dir="${scale_results_dir}/step-$(printf '%03d' ${vm_count})-vms"

        log_info ""
        log_info "=== Backfill Step: ${vm_count} VMs (rate_iops=${rate_iops}) ==="

        if ! run_ramp_step "${pool_name}" "${sc_name}" "${vm_count}" "${rate_iops}" "${step_dir}"; then
          log_warn "[ramp] Resource ceiling hit at ${vm_count} VMs during backfill"
          break
        fi

        metrics_line=$(extract_step_metrics "${step_dir}" "${vm_count}" "${rate_iops}" "${sla_ms}")
        echo "${metrics_line}" >> "${ramp_csv}"

        step_p99_ms=$(echo "${metrics_line}" | awk -F',' '{print $8}')
        sla_pass=$(echo "${metrics_line}" | awk -F',' '{print $9}')

        step_elapsed=$(( $(date +%s) - step_start_time ))
        log_info "[ramp] ${vm_count} VMs: p99=${step_p99_ms}ms (SLA=${sla_ms}ms) → ${sla_pass} [$(_format_duration ${step_elapsed})]"

        if [[ "${sla_pass}" == "false" ]]; then
          # Backfill found the real SLA tipping point — record it as the
          # breach, replacing any Phase 1 resource-ceiling count whose step
          # produced no metrics row in the CSV.
          first_fail_count="${vm_count}"
          resource_ceiling=false
          break
        fi

        last_pass_count="${vm_count}"
        vm_count=$(( vm_count + step_size ))
      done
    fi
  fi

  # ─── Generate summary JSON ───
  capacity_vms="${last_pass_count}"
  capacity_line=""
  breach_line=""

  # `|| true` keeps the assignment alive when grep finds no matching row.
  # `first_fail_count` can be a step that exited before metrics were written
  # (resource ceiling); without this, set -o pipefail propagates the grep
  # failure out of the command substitution and set -e kills the script.
  if [[ ${capacity_vms} -gt 0 ]]; then
    capacity_line=$(grep "^${capacity_vms}," "${ramp_csv}" | tail -1 || true)
  fi
  if [[ ${first_fail_count} -gt 0 ]]; then
    breach_line=$(grep "^${first_fail_count}," "${ramp_csv}" | tail -1 || true)
  fi

  capacity_iops=0
  capacity_p99="0"
  if [[ -n "${capacity_line}" ]]; then
    capacity_iops=$(echo "${capacity_line}" | awk -F',' '{print $3 + $4}')
    capacity_p99=$(echo "${capacity_line}" | awk -F',' '{print $8}')
  fi

  breach_p99="0"
  if [[ -n "${breach_line}" ]]; then
    breach_p99=$(echo "${breach_line}" | awk -F',' '{print $8}')
  fi

  step_count=$(( $(wc -l < "${ramp_csv}") - 1 ))

  cat > "${ramp_summary}" <<JSONEOF
{
  "pool": "${pool_name}",
  "storage_class": "${sc_name}",
  "rate_iops": ${rate_iops},
  "latency_sla_ms": ${sla_ms},
  "capacity_vms": ${capacity_vms},
  "total_iops_at_capacity": ${capacity_iops},
  "p99_at_capacity_ms": ${capacity_p99},
  "breach_vms": ${first_fail_count},
  "p99_at_breach_ms": ${breach_p99},
  "resource_ceiling": ${resource_ceiling},
  "steps": ${step_count},
  "cluster_description": "${CLUSTER_DESCRIPTION}",
  "run_id": "${RUN_ID}",
  "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
}
JSONEOF

  # ─── Generate reports ───
  report_html="${REPORTS_DIR}/scale-test-${pool_name}-${rate_iops}iops-${RUN_ID}.html"
  generate_scale_test_report "${ramp_csv}" "${ramp_summary}" "${report_html}"

  suite_elapsed=$(( $(date +%s) - suite_start_time ))
  log_info ""
  log_info "=========================================="
  log_info "Scale Test Complete"
  log_info "=========================================="
  log_info "Pool:     ${pool_name} (${sc_name})"
  log_info "Capacity: ${capacity_vms} VMs at ${rate_iops} IOPS/VM (p99 < ${sla_ms}ms)"
  if [[ ${first_fail_count} -gt 0 ]]; then
    log_info "Breach:   ${first_fail_count} VMs (p99=${breach_p99}ms)"
  fi
  log_info "Steps:    ${step_count}"
  log_info "Time:     $(_format_duration ${suite_elapsed})"
  log_info "CSV:      ${ramp_csv}"
  log_info "Report:   ${report_html}"
  log_info "Summary:  ${ramp_summary}"
  exit 0
fi

# ===========================================================================
# QD-Sweep mode
#
# Fixes VM count at N, then sweeps a list of queue depths to characterise
# how latency and throughput respond to increasing QD under a rated workload.
# VMs are created once, then fio jobs are replaced for each QD step —
# avoiding repeated VM lifecycle overhead.
#
# Requires --pool. VM count defaults to TUNE_FIXED_VMS; QD list defaults to
# TUNE_QD_LIST; per-VM IOPS rate defaults to TUNE_RATE_IOPS.
# ===========================================================================
if [[ "${QD_SWEEP_MODE}" == true ]]; then
  mkdir -p "${RESULTS_DIR}" "${REPORTS_DIR}"
  ensure_ssh_key
  source "${SCRIPT_DIR}/lib/report-helpers.sh"

  # Signal handler — clean up VMs on Ctrl+C
  cleanup_qd_sweep() {
    trap 'exit 130' INT TERM
    log_warn "Interrupted — cleaning up qd-sweep VMs..."
    kill $(jobs -rp) 2>/dev/null || true
    wait 2>/dev/null || true
    oc delete vm -n "${TEST_NAMESPACE}" -l "app=vm-perf-test,perf-test/run-id=${RUN_ID}" --wait=false 2>/dev/null || true
    oc delete secret -n "${TEST_NAMESPACE}" -l "perf-test/run-id=${RUN_ID}" --wait=false 2>/dev/null || true
    oc delete pvc -n "${TEST_NAMESPACE}" -l "perf-test/run-id=${RUN_ID}" --wait=false 2>/dev/null || true
    exit 130
  }
  trap cleanup_qd_sweep INT TERM

  # ─── Dry-run ───
  if [[ "${DRY_RUN}" == true ]]; then
    log_info ""
    log_info "=== DRY RUN — qd-sweep Preview ==="
    log_info ""
    log_info "pool:        ${FILTER_POOL}"
    log_info "fixed-vms:   ${FIXED_VMS}"
    log_info "qd-list:     ${QD_LIST}"
    log_info "rate-iops:   ${RATE_IOPS} per VM"
    log_info "latency-sla: ${LATENCY_SLA} ms"
    log_info "tune-cfg:    ${TUNE_CFG_NAME}"
    _qd_count=$(echo "${QD_LIST}" | awk -F',' '{print NF}')
    log_info "permutations: 1 (population reused across QDs) × ${_qd_count} QD steps"
    log_info ""
    log_info "VMs created once, fio replaced for each QD — no repeated VM lifecycle."
    log_info "fio profile:  mixed-70-30-rated, 4k, numjobs=1, 10G file"
    log_info "VM spec:      small (2 vCPU, 4Gi), 150Gi PVC"
    log_info ""
    log_info "No resources will be created (dry run)."
    exit 0
  fi

  # ─── qd_sweep_main ───
  qd_sweep_main() {
    local pool="${FILTER_POOL}"
    local cfg="${TUNE_CFG_NAME}"
    local n="${FIXED_VMS}"
    local rate_iops="${RATE_IOPS}"
    local sla="${LATENCY_SLA}"

    local out_dir="${RESULTS_DIR}/${RUN_ID}/qd-sweep/${pool}/${cfg}"
    local raw_root="${out_dir}/raw"
    local qd_csv="${out_dir}/qd.csv"
    local qd_summary="${out_dir}/qd-summary.json"
    mkdir -p "${raw_root}"

    log_info "=== qd-sweep: pool=${pool} cfg=${cfg} n=${n} qds=${QD_LIST} ==="

    # CSV header (only write if file is new)
    if [[ ! -f "${qd_csv}" ]]; then
      echo "vm_count,qd,rate_iops,total_read_iops,total_write_iops,total_bw_mbs,avg_p50_read_ms,avg_p95_read_ms,max_p99_read_ms,avg_p50_write_ms,avg_p95_write_ms,max_p99_write_ms,sla_pass" > "${qd_csv}"
    fi

    # Resolve StorageClass for the pool
    local sc_name
    sc_name=$(get_storage_class_for_pool "${pool}") || { log_error "No SC for pool ${pool}"; return 1; }

    # Save and override fio params
    local saved_iodepth="${FIO_IODEPTH}" saved_numjobs="${FIO_NUMJOBS}"
    local saved_filesize="${FIO_TEST_FILE_SIZE}" saved_rate_iops="${FIO_RATE_IOPS}"
    local saved_fio_start_epoch="${FIO_START_EPOCH:-0}"
    FIO_NUMJOBS=1
    FIO_TEST_FILE_SIZE=10G
    FIO_RATE_IOPS="${rate_iops}"

    local profile_path="${SCRIPT_DIR}/fio-profiles/mixed-70-30-rated.fio"

    # Parse QD list into array
    local IFS_save="${IFS}"
    IFS=','; read -r -a qd_arr <<< "${QD_LIST}"; IFS="${IFS_save}"

    local first_qd="${qd_arr[0]}"
    FIO_IODEPTH="${first_qd}"

    # Sync barrier: budget for full VM boot + prefill + buffer
    export FIO_START_EPOCH=$(( $(date +%s) + SCALE_SYNC_BARRIER_SECS ))
    log_info "[qd-sweep] Sync barrier: fio measurement starts at epoch ${FIO_START_EPOCH} (+${SCALE_SYNC_BARRIER_SECS}s)"

    # Render initial fio + cloud-init for the first QD
    local rendered_fio
    rendered_fio=$(render_fio_profile "${profile_path}" "4k")
    local cloud_init_content
    cloud_init_content=$(render_cloud_init \
      "${SCRIPT_DIR}/cloud-init/fio-runner.yaml" \
      "${rendered_fio}" \
      "qd-sweep-vm" \
      "/mnt/data")

    # ─── Phase 1: Create VMs in batches ─────────────────────────────────────
    local -a vm_names=()
    local vm_create_failed=false batch_count=0 i
    for ((i=1; i<=n; i++)); do
      local vm_name="qdsw-${pool}-${cfg}-$(printf '%03d' "${i}")"
      vm_name="${vm_name,,}"
      vm_name="${vm_name//[^a-z0-9-]/-}"
      vm_name="${vm_name:0:63}"
      vm_name="${vm_name%-}"
      vm_names+=("${vm_name}")

      create_test_vm "${vm_name}" "${sc_name}" "150Gi" "2" "4Gi" \
        "${cloud_init_content}" "${pool}" "small" \
        "${SCRIPT_DIR}/vm-templates/vm-template.yaml" || {
          log_error "[qd-sweep] Failed to create VM ${vm_name}"
          vm_create_failed=true
          break
        }

      ((batch_count += 1))
      if (( batch_count >= SCALE_VM_BATCH_SIZE )); then
        log_info "[qd-sweep] Batch ${i}/${n} submitted, pausing..."
        sleep 5
        batch_count=0
      fi
    done

    # On creation ceiling, clean up and write a minimal summary
    if [[ "${vm_create_failed}" == "true" ]] || (( ${#vm_names[@]} < n )); then
      log_warn "[qd-sweep] VM creation ceiling: ${#vm_names[@]}/${n}; cleaning up and recording resource_ceiling"
      for vm in "${vm_names[@]}"; do delete_test_vm "${vm}" & done; wait
      cat > "${qd_summary}" <<EOF
{"pool":"${pool}","tune_cfg_name":"${cfg}","vm_count_requested":${n},"vm_count_created":${#vm_names[@]},"resource_ceiling":true,"run_id":"${RUN_ID}","timestamp":"$(date -u +%Y-%m-%dT%H:%M:%SZ)"}
EOF
      FIO_IODEPTH="${saved_iodepth}"; FIO_NUMJOBS="${saved_numjobs}"
      FIO_TEST_FILE_SIZE="${saved_filesize}"; FIO_RATE_IOPS="${saved_rate_iops}"; FIO_START_EPOCH="${saved_fio_start_epoch}"
      return 0
    fi

    log_info "[qd-sweep] All ${n} VMs created, waiting for Running..."
    if ! wait_for_all_vms_running "${vm_names[@]}"; then
      log_error "[qd-sweep] Not all VMs started — cleaning up"
      for vm in "${vm_names[@]}"; do delete_test_vm "${vm}" & done; wait
      FIO_IODEPTH="${saved_iodepth}"; FIO_NUMJOBS="${saved_numjobs}"
      FIO_TEST_FILE_SIZE="${saved_filesize}"; FIO_RATE_IOPS="${saved_rate_iops}"; FIO_START_EPOCH="${saved_fio_start_epoch}"
      return 1
    fi

    # ─── Phase 2: Sweep QDs ─────────────────────────────────────────────────
    local qd
    for qd in "${qd_arr[@]}"; do
      local cp_key="qd-sweep:${pool}:${cfg}:${qd}"
      if grep -qF "${cp_key}" "${RESULTS_DIR}/${RUN_ID}.checkpoint" 2>/dev/null; then
        log_info "  QD=${qd}: already checkpointed, skipping"
        continue
      fi

      log_info "--- QD=${qd} ---"
      FIO_IODEPTH="${qd}"
      export FIO_START_EPOCH=$(( $(date +%s) + SCALE_SYNC_BARRIER_SECS ))
      log_info "[qd-sweep] QD=${qd}: sync barrier epoch ${FIO_START_EPOCH} (+${SCALE_SYNC_BARRIER_SECS}s)"

      # Re-render fio for the new QD and push to all VMs
      local fio_for_qd
      fio_for_qd=$(render_fio_profile "${profile_path}" "4k")
      for vm in "${vm_names[@]}"; do
        replace_fio_job "${vm}" "${fio_for_qd}" || log_warn "  replace_fio_job failed on ${vm}"
      done
      for vm in "${vm_names[@]}"; do
        restart_fio_service "${vm}" || log_warn "  restart_fio_service failed on ${vm}"
      done

      if ! wait_for_all_fio_complete "${vm_names[@]}"; then
        log_warn "[qd-sweep] Some fio tests did not complete for QD=${qd}"
      fi

      # Collect results into per-QD directory
      local qd_raw="${raw_root}/qd${qd}"
      mkdir -p "${qd_raw}"
      local -a collect_pids=()
      for vm in "${vm_names[@]}"; do
        collect_vm_results "${vm}" "${qd_raw}" &
        collect_pids+=($!)
      done
      for pid in "${collect_pids[@]}"; do wait "${pid}" || true; done

      # Aggregate one CSV row for this QD step
      aggregate_qd_step "${qd_raw}" "${n}" "${qd}" "${rate_iops}" "${sla}" >> "${qd_csv}"

      # Checkpoint this QD step
      mkdir -p "$(dirname "${RESULTS_DIR}/${RUN_ID}.checkpoint")"
      echo "${cp_key}" >> "${RESULTS_DIR}/${RUN_ID}.checkpoint"
    done

    # ─── Phase 3: Cleanup + summary ─────────────────────────────────────────
    log_info "[qd-sweep] Sweep complete; deleting ${#vm_names[@]} VMs"
    for vm in "${vm_names[@]}"; do delete_test_vm "${vm}" & done; wait

    generate_qd_summary "${qd_csv}" "${qd_summary}" \
      "${pool}" "${cfg}" "${n}" "${rate_iops}" "${sla}"

    # Restore fio params
    FIO_IODEPTH="${saved_iodepth}"; FIO_NUMJOBS="${saved_numjobs}"
    FIO_TEST_FILE_SIZE="${saved_filesize}"; FIO_RATE_IOPS="${saved_rate_iops}"; FIO_START_EPOCH="${saved_fio_start_epoch}"

    log_info "=== qd-sweep complete: ${qd_csv} ==="
  }

  qd_sweep_main
  exit $?
fi

# ---------------------------------------------------------------------------
# Setup
# ---------------------------------------------------------------------------
mkdir -p "${RESULTS_DIR}" "${REPORTS_DIR}"
ensure_ssh_key

# Get all storage pools
mapfile -t ALL_POOLS < <(get_all_storage_pools)

if [[ -n "${FILTER_POOL}" ]]; then
  ALL_POOLS=("${FILTER_POOL}")
  log_info "Filtering to pool: ${FILTER_POOL}"
fi

# ---------------------------------------------------------------------------
# Auto-scale parallel pools based on cluster capacity
# ---------------------------------------------------------------------------
calculate_max_parallel_pools() {
  local total_mem_gi total_cpu

  # Query total allocatable memory from worker nodes and convert to GiB.
  # Kubernetes quantities may use suffixes: m (milli), Ki, Mi, Gi, or bare bytes.
  total_mem_gi=$(oc get nodes -l node-role.kubernetes.io/worker= \
    -o jsonpath='{range .items[*]}{.status.allocatable.memory}{"\n"}{end}' | \
    awk '{
      val=$1
      if (val ~ /m$/) { gsub(/m$/,"",val); bytes=val/1000 }
      else if (val ~ /Ki$/) { gsub(/Ki$/,"",val); bytes=val*1024 }
      else if (val ~ /Mi$/) { gsub(/Mi$/,"",val); bytes=val*1048576 }
      else if (val ~ /Gi$/) { gsub(/Gi$/,"",val); bytes=val*1073741824 }
      else { bytes=val+0 }
      s += bytes
    } END { printf "%.0f", s/1073741824 }')

  # Query total allocatable CPU from worker nodes and convert to whole cores.
  # Values may be in millicores (e.g. "95680m") or whole cores (e.g. "96").
  total_cpu=$(oc get nodes -l node-role.kubernetes.io/worker= \
    -o jsonpath='{range .items[*]}{.status.allocatable.cpu}{"\n"}{end}' | \
    awk '{
      val=$1
      if (val ~ /m$/) { gsub(/m$/,"",val); cores=val/1000 }
      else { cores=val+0 }
      s += cores
    } END { printf "%.0f", s }')

  # Reserve 40% for system pods, ODF, kubevirt, etc.
  local avail_mem_gi=$(( total_mem_gi * 60 / 100 ))
  local avail_cpu=$(( total_cpu * 60 / 100 ))

  # Calculate average resource usage per pool across all VM-group combinations.
  # Each pool cycles through (vm_size × concurrency) groups. Using the average
  # rather than the peak allows more parallelism — when two pools occasionally
  # hit their largest group simultaneously, K8s scheduling queues VMs as Pending
  # until resources free up, which is safe and self-correcting.
  local sum_mem=0 sum_cpu=0 group_count=0
  for vm_def in "${VM_SIZES[@]}"; do
    IFS=':' read -r _ vcpu mem <<< "${vm_def}"
    local mem_val=${mem%Gi}
    for level in "${CONCURRENCY_LEVELS[@]}"; do
      sum_mem=$(( sum_mem + level * mem_val ))
      sum_cpu=$(( sum_cpu + level * vcpu ))
      group_count=$(( group_count + 1 ))
    done
  done

  local avg_mem_per_pool=$(( group_count > 0 ? sum_mem / group_count : 1 ))
  local avg_cpu_per_pool=$(( group_count > 0 ? sum_cpu / group_count : 1 ))
  [[ ${avg_mem_per_pool} -eq 0 ]] && avg_mem_per_pool=1
  [[ ${avg_cpu_per_pool} -eq 0 ]] && avg_cpu_per_pool=1

  # Max parallel = min(mem-limited, cpu-limited, pool-count)
  local max_by_mem=$(( avail_mem_gi / avg_mem_per_pool ))
  local max_by_cpu=$(( avail_cpu / avg_cpu_per_pool ))
  local result=$(( max_by_mem < max_by_cpu ? max_by_mem : max_by_cpu ))
  [[ ${result} -lt 1 ]] && result=1
  [[ ${result} -gt ${#ALL_POOLS[@]} ]] && result=${#ALL_POOLS[@]}

  log_info "Auto-parallel: ${avail_mem_gi}Gi mem, ${avail_cpu} CPU available → ${result} concurrent pools (avg/pool: ${avg_mem_per_pool}Gi, ${avg_cpu_per_pool} CPU)"
  echo "${result}"
}

# Resolve PARALLEL_POOLS if "auto"
if [[ "${PARALLEL_POOLS}" == "auto" ]]; then
  PARALLEL_POOLS=$(calculate_max_parallel_pools)
fi

log_info "=== VM Storage Performance Test Suite ==="
log_info "Run ID:        ${RUN_ID}"
log_info "Pools:         ${ALL_POOLS[*]}"
log_info "VM Sizes:      ${VM_SIZES[*]}"
log_info "PVC Sizes:     ${PVC_SIZES[*]}"
log_info "Concurrency:   ${CONCURRENCY_LEVELS[*]}"
log_info "fio Profiles:  ${FIO_PROFILES[*]}"
log_info "Block Sizes:   ${FIO_BLOCK_SIZES[*]}"
if [[ "${PARALLEL_POOLS}" -gt 1 ]]; then
  log_info "Parallel:      ${PARALLEL_POOLS} pools"
fi

# ---------------------------------------------------------------------------
# Trap handler — clean up running VMs on interruption
# ---------------------------------------------------------------------------
declare -a pool_pids=()
cleanup_on_exit() {
  trap 'exit 130' INT TERM   # Second Ctrl+C exits immediately
  log_warn "Interrupted — cleaning up running VMs..."
  # Kill any background pool jobs (use tracked PIDs + fallback to jobs -rp)
  for pid in "${pool_pids[@]:-}"; do
    [[ -n "${pid}" ]] && kill "${pid}" 2>/dev/null || true
  done
  kill $(jobs -rp) 2>/dev/null || true
  wait 2>/dev/null || true
  oc delete vm -n "${TEST_NAMESPACE}" -l "perf-test/run-id=${RUN_ID}" --wait=false 2>/dev/null || true
  oc delete secret -n "${TEST_NAMESPACE}" -l "perf-test/run-id=${RUN_ID}" --wait=false 2>/dev/null || true
  oc delete pvc -n "${TEST_NAMESPACE}" -l "perf-test/run-id=${RUN_ID}" --wait=false 2>/dev/null || true
  exit 130
}
trap cleanup_on_exit INT TERM

# ---------------------------------------------------------------------------
# Helper: check if a profile defines its own block sizes
# ---------------------------------------------------------------------------
is_fixed_bs_profile() {
  local profile="$1"
  printf '%s\n' "${FIO_FIXED_BS_PROFILES[@]}" | grep -qx "${profile}"
}

# ---------------------------------------------------------------------------
# Resume/checkpoint helpers
# ---------------------------------------------------------------------------
CHECKPOINT_FILE="${RESULTS_DIR}/${RUN_ID}.checkpoint"

# Load checkpoint from a previous run
declare -A COMPLETED_TESTS=()
if [[ -n "${RESUME_RUN_ID}" ]]; then
  local_checkpoint="${RESULTS_DIR}/${RESUME_RUN_ID}.checkpoint"
  if [[ -f "${local_checkpoint}" ]]; then
    while IFS= read -r line; do
      COMPLETED_TESTS["${line}"]=1
    done < "${local_checkpoint}"
    log_info "Resuming run ${RESUME_RUN_ID}: ${#COMPLETED_TESTS[@]} tests already completed"
    # Reuse the original RUN_ID for results continuity
    RUN_ID="${RESUME_RUN_ID}"
    CHECKPOINT_FILE="${RESULTS_DIR}/${RUN_ID}.checkpoint"
  else
    log_error "Checkpoint file not found: ${local_checkpoint}"
    exit 1
  fi
fi

record_checkpoint() {
  local key="$1"
  echo "${key}" >> "${CHECKPOINT_FILE}"
}

is_test_completed() {
  local key="$1"
  [[ -n "${COMPLETED_TESTS[${key}]+x}" ]]
}

# ---------------------------------------------------------------------------
# Test filter/exclude helpers
# ---------------------------------------------------------------------------
# Matches "pool:size:pvc:conc:profile:bs" against a pattern with * wildcards
matches_pattern() {
  local value="$1"
  local pattern="$2"

  # Split both into colon-separated fields
  IFS=':' read -ra val_parts <<< "${value}"
  IFS=':' read -ra pat_parts <<< "${pattern}"

  # Must have same number of fields
  [[ ${#val_parts[@]} -ne ${#pat_parts[@]} ]] && return 1

  for ((i=0; i<${#val_parts[@]}; i++)); do
    [[ "${pat_parts[i]}" == "*" ]] && continue
    [[ "${val_parts[i]}" != "${pat_parts[i]}" ]] && return 1
  done
  return 0
}

# True if the key matches any of the patterns that follow it.
matches_any_pattern() {
  local key="$1" pattern
  shift
  for pattern in "$@"; do
    matches_pattern "${key}" "${pattern}" && return 0
  done
  return 1
}

# A test runs if it matches any --filter (or none was given) and no --exclude.
should_run_test() {
  local key="$1"
  if [[ ${#FILTER_PATTERNS[@]} -gt 0 ]] && ! matches_any_pattern "${key}" "${FILTER_PATTERNS[@]}"; then
    return 1
  fi
  if [[ ${#EXCLUDE_PATTERNS[@]} -gt 0 ]] && matches_any_pattern "${key}" "${EXCLUDE_PATTERNS[@]}"; then
    return 1
  fi
  return 0
}

# ---------------------------------------------------------------------------
# Calculate test count for a single pool (same matrix for all pools)
# ---------------------------------------------------------------------------
calculate_pool_tests() {
  local count=0
  for _ in "${VM_SIZES[@]}"; do
    for _ in "${PVC_SIZES[@]}"; do
      for _ in "${CONCURRENCY_LEVELS[@]}"; do
        for fio_profile in "${FIO_PROFILES[@]}"; do
          if is_fixed_bs_profile "${fio_profile}"; then
            ((count += 1))
          else
            for block_size in "${FIO_BLOCK_SIZES[@]}"; do
              if [[ "${OVERVIEW_MODE}" == true ]]; then
                [[ "${fio_profile}" == "random-rw" && "${block_size}" != "4k" ]] && continue
                [[ "${fio_profile}" == "sequential-rw" && "${block_size}" != "1M" ]] && continue
              fi
              if [[ "${RANK_MODE}" == true ]]; then
                [[ "${fio_profile}" == "random-rw" && "${block_size}" != "4k" ]] && continue
                [[ "${fio_profile}" == "sequential-rw" && "${block_size}" != "1M" ]] && continue
                [[ "${fio_profile}" == "mixed-70-30" && "${block_size}" != "4k" ]] && continue
              fi
              ((count += 1))
            done
          fi
        done
      done
    done
  done
  echo "${count}"
}

pool_test_count=$(calculate_pool_tests)
total_tests=$(( pool_test_count * ${#ALL_POOLS[@]} ))
log_info "Total test permutations: ${total_tests}"

# ---------------------------------------------------------------------------
# fio job sections in a profile. They run one after another (stonewall), each
# for FIO_RUNTIME + FIO_RAMP_TIME.
# ---------------------------------------------------------------------------
count_job_sections() {
  grep '^\[' "${SCRIPT_DIR}/fio-profiles/$1.fio" | grep -vc '^\[global\]'
}

# ---------------------------------------------------------------------------
# Dry-run mode — preview the test matrix and exit
# ---------------------------------------------------------------------------
if [[ "${DRY_RUN}" == true ]]; then
  log_info ""
  log_info "=== DRY RUN — Test Matrix Preview ==="
  log_info ""

  # Calculate resource requirements
  max_concurrent_vms=0
  max_pvc_storage_gi=0
  for vm_def in "${VM_SIZES[@]}"; do
    IFS=':' read -r _ _ _ <<< "${vm_def}"
    for pvc_size in "${PVC_SIZES[@]}"; do
      local_pvc_gi="${pvc_size%Gi}"
      for level in "${CONCURRENCY_LEVELS[@]}"; do
        if [[ ${level} -gt ${max_concurrent_vms} ]]; then
          max_concurrent_vms=${level}
        fi
        total_pvc=$(( level * local_pvc_gi ))
        if [[ ${total_pvc} -gt ${max_pvc_storage_gi} ]]; then
          max_pvc_storage_gi=${total_pvc}
        fi
      done
    done
  done

  # Count groups and permutations
  group_count=0
  test_count=0
  section_count=0
  filter_skipped=0
  declare -A job_sections=()
  for profile in "${FIO_PROFILES[@]}"; do
    job_sections["${profile}"]=$(count_job_sections "${profile}")
  done
  for pool_name in "${ALL_POOLS[@]}"; do
    for vm_def in "${VM_SIZES[@]}"; do
      IFS=':' read -r size_label _ _ <<< "${vm_def}"
      for pvc_size in "${PVC_SIZES[@]}"; do
        for conc in "${CONCURRENCY_LEVELS[@]}"; do
          group_has_tests=false
          for profile in "${FIO_PROFILES[@]}"; do
            if is_fixed_bs_profile "${profile}"; then
              key="${pool_name}:${size_label}:${pvc_size}:${conc}:${profile}:native"
              if should_run_test "${key}"; then
                ((test_count += 1))
                ((section_count += job_sections[${profile}]))
                group_has_tests=true
              else
                ((filter_skipped += 1))
              fi
            else
              for bs in "${FIO_BLOCK_SIZES[@]}"; do
                if [[ "${OVERVIEW_MODE}" == true ]]; then
                  [[ "${profile}" == "random-rw" && "${bs}" != "4k" ]] && continue
                  [[ "${profile}" == "sequential-rw" && "${bs}" != "1M" ]] && continue
                fi
                if [[ "${RANK_MODE}" == true ]]; then
                  [[ "${profile}" == "random-rw" && "${bs}" != "4k" ]] && continue
                  [[ "${profile}" == "sequential-rw" && "${bs}" != "1M" ]] && continue
                  [[ "${profile}" == "mixed-70-30" && "${bs}" != "4k" ]] && continue
                fi
                key="${pool_name}:${size_label}:${pvc_size}:${conc}:${profile}:${bs}"
                if should_run_test "${key}"; then
                  ((test_count += 1))
                  ((section_count += job_sections[${profile}]))
                  group_has_tests=true
                else
                  ((filter_skipped += 1))
                fi
              done
            fi
          done
          [[ "${group_has_tests}" == true ]] && ((group_count += 1))
        done
      done
    done
  done

  log_info "Storage pools:       ${ALL_POOLS[*]}"
  log_info "VM sizes:            ${VM_SIZES[*]}"
  log_info "PVC sizes:           ${PVC_SIZES[*]}"
  log_info "Concurrency levels:  ${CONCURRENCY_LEVELS[*]}"
  log_info "fio profiles:        ${FIO_PROFILES[*]}"
  log_info "Block sizes:         ${FIO_BLOCK_SIZES[*]}"
  log_info ""
  log_info "Test permutations:   ${test_count}"
  [[ ${filter_skipped} -gt 0 ]] && log_info "Filtered out:        ${filter_skipped}"
  log_info "VM groups:           ${group_count}"
  log_info "Max concurrent VMs:  ${max_concurrent_vms}"
  log_info "Max PVC storage:     ${max_pvc_storage_gi}Gi (per group)"
  if [[ "${PARALLEL_POOLS}" -gt 1 ]]; then
    log_info "Parallel pools:      ${PARALLEL_POOLS}"
    log_info "Max total PVC:       $(( max_pvc_storage_gi * PARALLEL_POOLS ))Gi (worst case)"
  fi
  log_info ""
  estimate_s=$(( section_count * (FIO_RUNTIME + FIO_RAMP_TIME) + test_count * 60 ))
  log_info "Estimated runtime:   ~${estimate_s}s / ~$(( estimate_s / 60 ))min (${section_count} fio job sections of ${FIO_RUNTIME}s runtime + ${FIO_RAMP_TIME}s ramp, plus ~60s overhead per test)"
  log_info ""
  log_info "No resources will be created (dry run)."
  exit 0
fi

# ---------------------------------------------------------------------------
# Run all tests for a single storage pool
# ---------------------------------------------------------------------------
run_single_pool() {
  local pool_name="$1"

  # Per-pool tracking
  local pool_start_time pool_tests pool_passed pool_total_tests
  local test_num=0
  local failed_tests=0
  local skipped_tests=0

  pool_start_time=$(date +%s)
  pool_tests=0
  pool_passed=0
  pool_total_tests="${pool_test_count}"

  local local_sc
  local_sc=$(get_storage_class_for_pool "${pool_name}")

  # Verify StorageClass exists
  if ! oc get sc "${local_sc}" &>/dev/null; then
    log_warn "[${pool_name}] StorageClass ${local_sc} not found — skipping pool"
    mkdir -p "${RESULTS_DIR}/${pool_name}"
    echo "0 0 0 ${pool_total_tests}" > "${RESULTS_DIR}/${pool_name}/.pool-summary"
    return 0
  fi

  # Verify pool health for custom ODF pools (rep3 uses default cluster pool)
  local odf_pool_name="perf-test-${pool_name}"
  if oc get cephblockpool "${odf_pool_name}" -n "${ODF_NAMESPACE}" &>/dev/null; then
    local pool_phase
    pool_phase=$(oc get cephblockpool "${odf_pool_name}" -n "${ODF_NAMESPACE}" \
      -o jsonpath='{.status.phase}' 2>/dev/null || echo "unknown")
    if [[ "${pool_phase}" != "Ready" ]]; then
      log_warn "[${pool_name}] CephBlockPool ${odf_pool_name} is not Ready (phase=${pool_phase}) — skipping pool"
      mkdir -p "${RESULTS_DIR}/${pool_name}"
      echo "0 0 0 ${pool_total_tests}" > "${RESULTS_DIR}/${pool_name}/.pool-summary"
      return 0
    fi
  elif oc get cephfilesystem "${odf_pool_name}" -n "${ODF_NAMESPACE}" &>/dev/null; then
    local fs_phase
    fs_phase=$(oc get cephfilesystem "${odf_pool_name}" -n "${ODF_NAMESPACE}" \
      -o jsonpath='{.status.phase}' 2>/dev/null || echo "unknown")
    if [[ "${fs_phase}" != "Ready" ]]; then
      log_warn "[${pool_name}] CephFilesystem ${odf_pool_name} is not Ready (phase=${fs_phase}) — skipping pool"
      mkdir -p "${RESULTS_DIR}/${pool_name}"
      echo "0 0 0 ${pool_total_tests}" > "${RESULTS_DIR}/${pool_name}/.pool-summary"
      return 0
    fi
  fi

  for vm_size_def in "${VM_SIZES[@]}"; do
    IFS=':' read -r size_label vcpu memory <<< "${vm_size_def}"

    for pvc_size in "${PVC_SIZES[@]}"; do

      for concurrency in "${CONCURRENCY_LEVELS[@]}"; do

        # -----------------------------------------------------------------
        # Build ordered list of (profile, block_size) permutations for group
        # -----------------------------------------------------------------
        local -a group_profiles=()
        local -a group_block_sizes=()

        for fio_profile in "${FIO_PROFILES[@]}"; do
          local profile_path="${SCRIPT_DIR}/fio-profiles/${fio_profile}.fio"

          if [[ ! -f "${profile_path}" ]]; then
            log_warn "[${pool_name}] fio profile not found: ${profile_path}"
            ((skipped_tests += 1))
            continue
          fi

          if is_fixed_bs_profile "${fio_profile}"; then
            group_profiles+=("${fio_profile}")
            group_block_sizes+=("native")
          else
            for block_size in "${FIO_BLOCK_SIZES[@]}"; do
              # Overview mode: only pair each profile with its most informative block size
              if [[ "${OVERVIEW_MODE}" == true ]]; then
                [[ "${fio_profile}" == "random-rw" && "${block_size}" != "4k" ]] && continue
                [[ "${fio_profile}" == "sequential-rw" && "${block_size}" != "1M" ]] && continue
              fi
              # Rank mode: each profile paired with its canonical block size
              if [[ "${RANK_MODE}" == true ]]; then
                [[ "${fio_profile}" == "random-rw" && "${block_size}" != "4k" ]] && continue
                [[ "${fio_profile}" == "sequential-rw" && "${block_size}" != "1M" ]] && continue
                [[ "${fio_profile}" == "mixed-70-30" && "${block_size}" != "4k" ]] && continue
              fi
              group_profiles+=("${fio_profile}")
              group_block_sizes+=("${block_size}")
            done
          fi
        done

        local group_size=${#group_profiles[@]}
        if [[ ${group_size} -eq 0 ]]; then
          continue
        fi

        # -----------------------------------------------------------------
        # Filter/resume: check if entire group can be skipped
        # -----------------------------------------------------------------
        local group_all_done=true
        local group_all_filtered=true
        for ((gi=0; gi<group_size; gi++)); do
          local chk_key="${pool_name}:${size_label}:${pvc_size}:${concurrency}:${group_profiles[gi]}:${group_block_sizes[gi]}"
          if should_run_test "${chk_key}" && ! is_test_completed "${chk_key}"; then
            group_all_done=false
          fi
          if should_run_test "${chk_key}"; then
            group_all_filtered=false
          fi
        done
        if [[ "${group_all_done}" == true ]] || [[ "${group_all_filtered}" == true ]]; then
          local skip_reason="already completed"
          [[ "${group_all_filtered}" == true ]] && skip_reason="filtered out"
          log_info "[${pool_name}] Skipping group vm=${size_label} pvc=${pvc_size} conc=${concurrency} (${group_size} tests ${skip_reason})"
          ((test_num += group_size))
          ((skipped_tests += group_size))
          continue
        fi

        # =================================================================
        # First permutation — create VMs with cloud-init baked fio job
        # =================================================================
        local first_profile="${group_profiles[0]}"
        local first_bs="${group_block_sizes[0]}"
        ((test_num += 1))

        log_info "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
        log_info "[${pool_name}] Test ${test_num}/${pool_total_tests}: vm=${size_label} pvc=${pvc_size} conc=${concurrency} profile=${first_profile} bs=${first_bs}"
        log_info "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

        local test_start_time
        test_start_time=$(date +%s)
        local test_failed=false
        ((pool_tests += 1))

        # Results directory for this specific test
        local test_results_dir="${RESULTS_DIR}/${pool_name}/${size_label}/${pvc_size}/${concurrency}/${first_profile}/${first_bs}"
        mkdir -p "${test_results_dir}"

        # Render fio profile with current block size
        local first_profile_path="${SCRIPT_DIR}/fio-profiles/${first_profile}.fio"
        local rendered_fio
        rendered_fio=$(render_fio_profile "${first_profile_path}" "${first_bs}")

        # Render cloud-init with the fio job
        local cloud_init_content
        cloud_init_content=$(render_cloud_init \
          "${SCRIPT_DIR}/cloud-init/fio-runner.yaml" \
          "${rendered_fio}" \
          "perf-vm" \
          "/mnt/data")

        # Create VMs (names shared across the group — no profile/bs suffix)
        local -a vm_names=()
        local vm_create_failed=false
        for ((i=1; i<=concurrency; i++)); do
          local vm_name="perf-${pool_name}-${size_label}-${pvc_size,,}-c${concurrency}-${i}"
          # Sanitize and truncate to 63 chars (K8s name limit)
          vm_name="${vm_name,,}"                     # lowercase
          vm_name="${vm_name//[^a-z0-9-]/-}"         # replace invalid chars
          vm_name="${vm_name:0:63}"                   # truncate
          vm_name="${vm_name%-}"                      # strip trailing dash
          vm_names+=("${vm_name}")

          create_test_vm \
            "${vm_name}" \
            "${local_sc}" \
            "${pvc_size}" \
            "${vcpu}" \
            "${memory}" \
            "${cloud_init_content}" \
            "${pool_name}" \
            "${size_label}" \
            "${SCRIPT_DIR}/vm-templates/vm-template.yaml" || {
              log_error "[${pool_name}] Failed to create VM ${vm_name}"
              vm_create_failed=true
              break
            }
        done

        # On VM creation failure, skip the entire group
        if [[ "${vm_create_failed}" == "true" ]]; then
          local skip_count=$(( group_size - 1 ))
          ((failed_tests += 1))
          ((skipped_tests += skip_count))
          ((test_num += skip_count))
          for vm in "${vm_names[@]}"; do
            delete_test_vm "${vm}" &
          done
          wait
          local test_elapsed=$(( $(date +%s) - test_start_time ))
          log_info "[${pool_name}] Test ${test_num}/${pool_total_tests} FAILED in $(_format_duration ${test_elapsed}) — skipping ${skip_count} remaining permutations in group"
          continue
        fi

        # Wait for all VMs to be running
        if ! wait_for_all_vms_running "${vm_names[@]}"; then
          log_error "[${pool_name}] Not all VMs started — cleaning up and skipping group"
          for vm in "${vm_names[@]}"; do
            delete_test_vm "${vm}" &
          done
          wait
          local skip_count=$(( group_size - 1 ))
          ((failed_tests += 1))
          ((skipped_tests += skip_count))
          ((test_num += skip_count))
          test_failed=true
          local test_elapsed=$(( $(date +%s) - test_start_time ))
          log_info "[${pool_name}] Test ${test_num}/${pool_total_tests} FAILED in $(_format_duration ${test_elapsed}) — skipping ${skip_count} remaining permutations in group"
          continue
        fi

        # Wait for fio to complete in all VMs (first run via cloud-init)
        if ! wait_for_all_fio_complete "${vm_names[@]}"; then
          log_warn "[${pool_name}] Some fio tests did not complete successfully"
          test_failed=true
        fi

        # Collect results from all VMs (parallel — each VM writes to a unique file)
        local -a collect_pids=()
        for vm in "${vm_names[@]}"; do
          collect_vm_results "${vm}" "${test_results_dir}" &
          collect_pids+=($!)
        done
        for pid in "${collect_pids[@]}"; do
          wait "${pid}" || true
        done

        # Per-test timing for first permutation
        if [[ "${test_failed}" != "true" ]]; then
          ((pool_passed += 1))
          record_checkpoint "${pool_name}:${size_label}:${pvc_size}:${concurrency}:${first_profile}:${first_bs}"
        else
          ((failed_tests += 1))
        fi
        local test_elapsed=$(( $(date +%s) - test_start_time ))
        local pool_elapsed=$(( $(date +%s) - pool_start_time ))
        if [[ "${test_failed}" != "true" ]]; then
          log_info "[${pool_name}] Test ${test_num}/${pool_total_tests} completed in $(_format_duration ${test_elapsed})"
        else
          log_info "[${pool_name}] Test ${test_num}/${pool_total_tests} FAILED in $(_format_duration ${test_elapsed})"
        fi
        if [[ ${test_num} -lt ${pool_total_tests} ]]; then
          local tests_remaining=$(( pool_total_tests - test_num ))
          local avg_per_test=$(( pool_elapsed / test_num ))
          local eta=$(( avg_per_test * tests_remaining ))
          log_info "[${pool_name}] Progress: ${test_num}/${pool_total_tests} tests done, $(_format_duration ${pool_elapsed}) elapsed, ~$(_format_duration ${eta}) remaining"
        fi

        # =================================================================
        # Subsequent permutations — reuse VMs via SSH fio job replacement
        # =================================================================
        for ((perm_idx=1; perm_idx<group_size; perm_idx++)); do
          local fio_profile="${group_profiles[${perm_idx}]}"
          local block_size="${group_block_sizes[${perm_idx}]}"
          ((test_num += 1))

          local perm_test_key="${pool_name}:${size_label}:${pvc_size}:${concurrency}:${fio_profile}:${block_size}"

          # Skip completed or filtered tests
          if is_test_completed "${perm_test_key}"; then
            log_info "[${pool_name}] Skipping test ${test_num}/${pool_total_tests} (${perm_test_key}) — already completed"
            ((skipped_tests += 1))
            continue
          fi
          if ! should_run_test "${perm_test_key}"; then
            log_info "[${pool_name}] Skipping test ${test_num}/${pool_total_tests} (${perm_test_key}) — filtered out"
            ((skipped_tests += 1))
            continue
          fi

          log_info "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
          log_info "[${pool_name}] Test ${test_num}/${pool_total_tests}: vm=${size_label} pvc=${pvc_size} conc=${concurrency} profile=${fio_profile} bs=${block_size}"
          log_info "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

          test_start_time=$(date +%s)
          test_failed=false
          ((pool_tests += 1))

          test_results_dir="${RESULTS_DIR}/${pool_name}/${size_label}/${pvc_size}/${concurrency}/${fio_profile}/${block_size}"
          mkdir -p "${test_results_dir}"

          local profile_path="${SCRIPT_DIR}/fio-profiles/${fio_profile}.fio"
          rendered_fio=$(render_fio_profile "${profile_path}" "${block_size}")

          # Replace fio job and restart service in all VMs (parallel)
          local reuse_failed=false
          local -a swap_pids=()
          local -A swap_pid_to_vm=()
          for vm in "${vm_names[@]}"; do
            (
              replace_fio_job "${vm}" "${rendered_fio}" && restart_fio_service "${vm}"
            ) &
            swap_pids+=($!)
            swap_pid_to_vm[$!]="${vm}"
          done
          for pid in "${swap_pids[@]}"; do
            if ! wait "${pid}"; then
              log_error "[${pool_name}] Failed to swap fio job in ${swap_pid_to_vm[${pid}]}"
              reuse_failed=true
            fi
          done

          if [[ "${reuse_failed}" == "true" ]]; then
            ((failed_tests += 1))
            test_failed=true
            test_elapsed=$(( $(date +%s) - test_start_time ))
            log_info "[${pool_name}] Test ${test_num}/${pool_total_tests} FAILED in $(_format_duration ${test_elapsed})"
            continue
          fi

          # Wait for fio to complete
          if ! wait_for_all_fio_complete "${vm_names[@]}"; then
            log_warn "[${pool_name}] Some fio tests did not complete successfully"
            test_failed=true
          fi

          # Collect results (parallel)
          collect_pids=()
          for vm in "${vm_names[@]}"; do
            collect_vm_results "${vm}" "${test_results_dir}" &
            collect_pids+=($!)
          done
          for pid in "${collect_pids[@]}"; do
            wait "${pid}" || true
          done

          # Per-test timing and progress
          if [[ "${test_failed}" != "true" ]]; then
            ((pool_passed += 1))
            record_checkpoint "${perm_test_key}"
          else
            ((failed_tests += 1))
          fi
          test_elapsed=$(( $(date +%s) - test_start_time ))
          pool_elapsed=$(( $(date +%s) - pool_start_time ))
          if [[ "${test_failed}" != "true" ]]; then
            log_info "[${pool_name}] Test ${test_num}/${pool_total_tests} completed in $(_format_duration ${test_elapsed})"
          else
            log_info "[${pool_name}] Test ${test_num}/${pool_total_tests} FAILED in $(_format_duration ${test_elapsed})"
          fi
          if [[ ${test_num} -lt ${pool_total_tests} ]]; then
            local tests_remaining=$(( pool_total_tests - test_num ))
            local avg_per_test=$(( pool_elapsed / test_num ))
            local eta=$(( avg_per_test * tests_remaining ))
            log_info "[${pool_name}] Progress: ${test_num}/${pool_total_tests} tests done, $(_format_duration ${pool_elapsed}) elapsed, ~$(_format_duration ${eta}) remaining"
          fi

          # Brief pause between tests to let storage settle
          sleep 5

        done  # permutation loop

        # =================================================================
        # Cleanup VMs after all permutations in this group
        # =================================================================
        log_info "[${pool_name}] Cleaning up VMs for this group..."
        for vm in "${vm_names[@]}"; do
          delete_test_vm "${vm}" &
        done
        wait

        # Brief pause between groups to let storage settle
        sleep 5

      done  # concurrency
    done  # pvc_size
  done  # vm_size

  # Per-pool summary
  local pool_elapsed=$(( $(date +%s) - pool_start_time ))
  if [[ ${pool_tests} -gt 0 ]]; then
    log_info "[${pool_name}] Pool complete: ${pool_passed}/${pool_tests} passed in $(_format_duration ${pool_elapsed})"
  fi

  # Write summary file for aggregation
  mkdir -p "${RESULTS_DIR}/${pool_name}"
  echo "${pool_tests} ${pool_passed} ${failed_tests} ${skipped_tests}" \
    > "${RESULTS_DIR}/${pool_name}/.pool-summary"
}

# ---------------------------------------------------------------------------
# Main test execution
# ---------------------------------------------------------------------------
suite_start_time=$(date +%s)

if [[ "${PARALLEL_POOLS}" -gt 1 ]]; then
  log_info "Running up to ${PARALLEL_POOLS} pools in parallel"
  pool_pids=()
  for pool_name in "${ALL_POOLS[@]}"; do
    # Job queue: wait for a slot if at capacity
    while [[ $(jobs -rp | wc -l) -ge ${PARALLEL_POOLS} ]]; do
      sleep 2
    done
    mkdir -p "${RESULTS_DIR}/${pool_name}"
    run_single_pool "${pool_name}" > "${RESULTS_DIR}/${pool_name}/pool.log" 2>&1 &
    pool_pids+=($!)
    log_info "  Started pool ${pool_name} (pid $!)"
  done
  # Wait for all remaining
  for pid in "${pool_pids[@]}"; do
    wait "${pid}" || true
  done
else
  # Sequential (original behavior, preserves existing output)
  for pool_name in "${ALL_POOLS[@]}"; do
    run_single_pool "${pool_name}"
  done
fi

# ---------------------------------------------------------------------------
# Summary — aggregate from .pool-summary files
# ---------------------------------------------------------------------------
suite_elapsed=$(( $(date +%s) - suite_start_time ))

total_run=0
total_passed=0
total_failed=0
total_skipped=0

for pool_name in "${ALL_POOLS[@]}"; do
  summary_file="${RESULTS_DIR}/${pool_name}/.pool-summary"
  if [[ -f "${summary_file}" ]]; then
    read -r pt pp pf ps < "${summary_file}"
    (( total_run += pt )) || true
    (( total_passed += pp )) || true
    (( total_failed += pf )) || true
    (( total_skipped += ps )) || true
  fi
done

log_info "=== Test Suite Complete ==="
log_info "Total tests: ${total_tests}"
log_info "Passed: ${total_passed}, Failed: ${total_failed}, Skipped: ${total_skipped}"
if [[ ${total_run} -gt 0 ]]; then
  avg_per_test=$(( suite_elapsed / total_run ))
  log_info "Total time: $(_format_duration ${suite_elapsed}) (avg $(_format_duration ${avg_per_test})/test)"
else
  log_info "Total time: $(_format_duration ${suite_elapsed})"
fi
log_info "Results in: ${RESULTS_DIR}"

if [[ "${PARALLEL_POOLS}" -gt 1 ]]; then
  log_info ""
  log_info "Per-pool results:"
  for pool_name in "${ALL_POOLS[@]}"; do
    summary_file="${RESULTS_DIR}/${pool_name}/.pool-summary"
    if [[ -f "${summary_file}" ]]; then
      read -r pt pp pf ps < "${summary_file}"
      log_info "  ${pool_name}: ${pp}/${pt} passed, ${pf} failed, ${ps} skipped (log: ${RESULTS_DIR}/${pool_name}/pool.log)"
    fi
  done
fi

log_info ""
log_info "Next steps:"
log_info "  1. Run ./05-collect-results.sh to aggregate results"
log_info "  2. Run ./06-generate-report.sh to create reports"
log_info "  3. Run ./07-cleanup.sh to remove storage pools (optional)"
