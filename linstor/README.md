# linstor

[LINSTOR](https://linbit.com/linstor/) block storage through the
[Piraeus operator](https://github.com/piraeusdatastore/piraeus-operator) on the OPM v2 line
(`opmodel.dev/catalogs/opm@v5` + `opmodel.dev/core@v1`; module path
`opmodel.dev/modules/linstor@v1`). It installs the Piraeus CRDs and the StorageClasses that
claims use to get LINSTOR volumes.

**Catalog 5:** from this version, a cluster with a `Platform` must have catalog 5
(`opmodel.dev/catalogs/opm@v5`) in it, and the controller must be 1.5.0 or newer. Without catalog 5
the new version is refused, and the application keeps running.

- **Upstream**: https://github.com/piraeusdatastore/piraeus-operator
- **Vendored CRDs**: piraeus-operator `v2.10.7` (LINSTOR v1.33.3, linstor-csi v1.11.2)

## What this module deploys

| Component | Kinds | Description |
|---|---|---|
| `crds` | CustomResourceDefinition (4) | `linstorclusters`, `linstornodeconnections`, `linstorsatelliteconfigurations` and `linstorsatellites` in group `piraeus.io`, all cluster-scoped, with the full upstream schemas. |
| `storageclasses` | StorageClass (one per `storageClasses` entry) | `linstor.csi.linbit.com` classes. The map key is the exact StorageClass name. |

## What it does not deploy

The module is deliberately partial. Install these separately, from the upstream operator
manifest of the same version with its four CRD documents removed:

- the operator runtime: the controller-manager and gencert Deployments, the validating webhook,
  the `image-config` ConfigMap, the RBAC and the namespace;
- a `LinstorCluster` object, which makes the operator start the LINSTOR controller, the CSI
  driver and the satellites;
- one or more `LinstorSatelliteConfiguration` objects, including the `storagePools` that
  `storagePool` below refers to, and any node-specific patch the platform needs.

The operator carries a runtime certificate generator, a fail-closed admission webhook and a
version-pinned image list that are coupled to each operator release, so they stay with upstream's
manifest.

Apply order: the operator runtime, then this module, then the `LinstorCluster` and satellite
configuration objects. On a fresh cluster the operator starts only after the CRDs exist, so the
StorageClasses of the first apply fail with "connection refused"; apply again once the operator
is Ready. See `DEPLOYMENT_NOTES.md`, which also covers what deleting an instance leaves behind
(the CRDs stay, the StorageClasses go).

## Configuration

See `#config` in `module.cue`. There is no image to configure: this module runs no workload.

`storageClasses` is a map. The key is the StorageClass name and is the name claims put in
`storageClassName`; it is never derived from the instance name. Each entry:

| Field | Default | Effect |
|---|---|---|
| `storagePool` | required | LINSTOR storage pool the volumes come from. Must exist on the satellites. |
| `placementCount` | `1` | Replicas LINSTOR places. Above 1 needs more than one node and `drbd` in `layerList`. |
| `layerList` | `drbd storage` | Layer stack. `storage` is plain backing storage without DRBD. |
| `allowRemoteVolumeAccess` | `"false"` | Allow diskless attach from a node with no replica. |
| `fsType` | `ext4` | Filesystem, `ext4` or `xfs`. |
| `isDefault` | `false` | Mark as the default StorageClass. At most one entry may set it; CUE rejects two. |
| `reclaimPolicy` | `Retain` | `Retain` or `Delete`. |
| `volumeBindingMode` | `WaitForFirstConsumer` | Or `Immediate`. |
| `allowVolumeExpansion` | `true` | Allow claims to grow. |

Provisioner, parameters, `reclaimPolicy` and `volumeBindingMode` are immutable on an existing
StorageClass. Changing one means deleting and recreating the class.

```cue
values: storageClasses: {
	"example-bulk": {
		storagePool: "bulk-pool"
		layerList:   "storage"
		isDefault:   true
	}
	"example-fast": {
		storagePool: "fast-pool"
		layerList:   "storage"
	}
}
```

An instance with no `storageClasses` entry installs the CRDs only.
