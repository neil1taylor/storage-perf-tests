# Evidence: Learn the Kubernetes concepts the storage tests use

## namespace
- **Statement:** The test namespace is `vm-perf-test`.
- **Source:** `TEST_NAMESPACE` default in `00-config.sh` line 90.

## labels
- **Statement:** The label keys in the example.
- **Source:** See `docs/architecture/project-architecture.md` labelling section; run ID format `perf-${TIMESTAMP}` in `00-config.sh` line 240.

## concepts
- **Statement:** Cluster, node, pod, namespace, label and manifest definitions.
- **Source:** Kubernetes documentation pages listed under Where these come from.

## Gaps
- The two-node picture is a simplification; the real clusters have three or more workers.
