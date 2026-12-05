# Evidence: Run storage pool tests in parallel with 04-run-tests.sh

## algorithm
- **Statement:** Auto-scaling reads allocatable memory and CPU from worker nodes, reserves 40%, averages demand across VM sizes and concurrency levels, caps at the pool count.
- **Source:** `04-run-tests.sh` `calculate_max_parallel_pools()` lines 945-1010.

## dispatch
- **Statement:** The dispatch loop uses `jobs -rp`, sleeps 2 s, tracks PIDs and uses `wait ... || true`.
- **Source:** `04-run-tests.sh` lines 1648-1660.

## summary
- **Statement:** `.pool-summary` has four numbers; the per-pool results lines are printed only when more than one pool runs in parallel.
- **Source:** `04-run-tests.sh` lines 1635 and 1699-1709. The numbers in the page's example output block are illustrative, not from a recorded run.

## signals
- **Statement:** Trap on INT and TERM kills pool PIDs and deletes VMs, secrets and PVCs by run-id label; a second Ctrl+C exits.
- **Source:** `04-run-tests.sh` `cleanup_on_exit` lines 1031-1044.

## example-3-node
- **Statement:** The worked 3-node example (3 x 96 CPU, 512 GiB; result capped at 9 pools).
- **Source:** Arithmetic from the algorithm: 3 x 512 = 1536 GiB; x 0.6 = 921 GiB; 3 x 96 = 288 cores; x 0.6 = 172 cores. The 9 pools is the pool count assumed for quick mode, not a recorded value.

## Gaps
- The example output block under "Error Isolation" is a format example; no run is recorded for it.
- Linux atomic-append claim (4 KiB) is general Linux behaviour, not cited.
