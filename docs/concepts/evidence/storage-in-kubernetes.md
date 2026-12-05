# Evidence: Understand PVs, PVCs and StorageClasses in Kubernetes

## objects
- **Statement:** PV, PVC, StorageClass, access and volume mode definitions.
- **Source:** Kubernetes documentation pages under Where these come from.

## csi-drivers
- **Statement:** The four backends: ODF, File CSI, Block CSI, Pool CSI.
- **Source:** `01-setup-storage-pools.sh` to `03-setup-block-storage.sh` headers; `get_all_storage_pools` in `lib/vm-helpers.sh`.

## Gaps
- The StorageClass names for IBM Cloud File CSI profiles are in `FILE_CSI_PROFILES` (`00-config.sh`); the page's table was not re-diffed against it.
