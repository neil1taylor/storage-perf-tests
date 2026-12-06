# How do I collect logs and health data for a failed test run?

Debug logging, the run log, Ceph health, VM status and events show where a test run failed. Use these commands before you search for a cause.

![A test run in seven stages from startup to report generation. The stage Startup is in bold, because this failure shows up there.](images/troubleshooting-collect-logs-and-health-for-a-failed-run.drawio.svg)

[Download the editable diagram](images/troubleshooting-collect-logs-and-health-for-a-failed-run.drawio.svg) to open it in draw.io. The bold label is the stage of a test run where this failure shows up, and the other stages are grey.

1. Startup.

## Terms used in this page

- **LOG_LEVEL**: the setting that controls how much the scripts log. `DEBUG` adds polling, rendering and timing detail.
- **Ceph toolbox**: the `rook-ceph-tools` pod, from which `ceph` commands run.

## What's happening

A test run failed, and you need to find which stage failed and why.

## Why it's happening

The scripts log each stage, and the cluster keeps the state of ODF, Ceph and the VMs. Both show the failing stage.

## How to fix it

1. Run with debug logging. It outputs detailed polling status, rendering steps and timing:

   ```bash
   LOG_LEVEL=DEBUG ./04-run-tests.sh
   ```

2. Follow the run log and search it for errors and warnings:

   ```bash
   tail -f results/perf-*.log
   grep -i error results/perf-*.log
   grep -i warn results/perf-*.log
   ```

3. Check the Ceph health:

   ```bash
   oc exec -n openshift-storage $(oc get pods -n openshift-storage -l app=rook-ceph-tools -o name) -- ceph status
   oc exec -n openshift-storage $(oc get pods -n openshift-storage -l app=rook-ceph-tools -o name) -- ceph osd tree
   oc exec -n openshift-storage $(oc get pods -n openshift-storage -l app=rook-ceph-tools -o name) -- ceph osd pool stats
   oc exec -n openshift-storage $(oc get pods -n openshift-storage -l app=rook-ceph-tools -o name) -- ceph health detail
   ```

4. Check the VMs and the virt-launcher pod:

   ```bash
   oc get vmi -n vm-perf-test
   oc describe vmi <vm-name> -n vm-perf-test
   oc get pods -n vm-perf-test -l vm.kubevirt.io/name=<vm-name>
   oc logs -n vm-perf-test <virt-launcher-pod> -c compute
   ```

5. Read the recent events:

   ```bash
   oc get events -n vm-perf-test --sort-by='.lastTimestamp' | tail -30
   ```

6. To test the template rendering pipeline by hand:

   ```bash
   source 00-config.sh
   source lib/vm-helpers.sh
   ensure_ssh_key

   # Render a fio profile
   render_fio_profile "fio-profiles/random-rw.fio" "4k"

   # Render cloud-init
   fio_content=$(render_fio_profile "fio-profiles/random-rw.fio" "4k")
   render_cloud_init "cloud-init/fio-runner.yaml" "$fio_content" "test-vm" "/mnt/data"
   ```

   [Template Rendering](../architecture/template-rendering.md) has more debugging tips.

## Next steps

- [All troubleshooting pages](troubleshooting.md)
- [Running Tests](running-tests.md): the normal test run
- [Configuration Reference](configuration-reference.md): the settings named on this page

## Where these come from

The symptoms are the messages that the suite scripts log; see `04-run-tests.sh`, `01-setup-storage-pools.sh` and `lib/` in the test suite files (see [Prepare a ROKS cluster and tools](../guides/prerequisites.md)). The Ceph, ODF and KubeVirt commands are the standard diagnostics: [Red Hat OpenShift Data Foundation documentation](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation), [KubeVirt user guide](https://kubevirt.io/user-guide/) and [Ceph pools](https://docs.ceph.com/en/latest/rados/operations/pools/).
