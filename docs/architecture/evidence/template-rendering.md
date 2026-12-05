# Evidence: Trace how fio profiles become VMs in the test suite

## stages
- **Statement:** Stage functions and their templates: `render_fio_profile` (line 228), `render_cloud_init` (195), `create_test_vm` (255).
- **Source:** `lib/vm-helpers.sh`.

## reuse
- **Statement:** `replace_fio_job` (594) and `restart_fio_service` (618) deliver the job over SSH to reused VMs.
- **Source:** `lib/vm-helpers.sh`.

## templates
- **Statement:** The template files exist: `cloud-init/fio-runner.yaml`, `vm-templates/vm-template.yaml`, `fio-profiles/*.fio`.
- **Source:** `ls` of the repository.

## Gaps
- Placeholder lists in the three "Substitutions" tables were kept from the earlier text and not re-diffed against the templates.
- The Helm and Kustomize comparison is a design explanation, not tied to a cited source.
