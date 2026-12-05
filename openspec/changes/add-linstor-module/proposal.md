## Why

A cluster that runs LINSTOR storage through the Piraeus operator needs the operator's CRDs and
the StorageClasses claims bind to, and the v2 line has no module for them. The legacy v0 train
carries a `linstor` module that installs the CRDs and StorageClasses; operators moving off that
train need a v2-line equivalent that renders the same StorageClasses.

## What Changes

**New module directory `linstor/` (release class `feat:`):** a port of the v0 module to core v2
and catalog v4.

- `crds` component: the four `piraeus.io` CustomResourceDefinitions, vendored from
  piraeus-operator v2.10.7 with their full upstream schemas.
- `storageclasses` component: one `linstor.csi.linbit.com` StorageClass per entry of
  `#config.storageClasses`, rendered as written.
- Registered in `release-please-config.json` and `.release-please-manifest.json` at `1.0.0`.

Path major: the module publishes as `opmodel.dev/modules/linstor@v1`. The legacy train publishes
this path at `v0` and the `v1` train never published it, so the cross-train major separation rule
holds.

**Not carried over, changed:**
- The map key of `storageClasses` is now the exact StorageClass name. v0 rendered
  `<release>-<key>`.
- `storagePool` has no default. v0 defaulted it to a pool name of one particular site.
- `allowRemoteVolumeAccess` accepts only `"true"` or `"false"`; v0 accepted any string.
- Two entries with `isDefault: true` fail at render time; v0 only said so in a comment.

**Out of scope:** the operator runtime, the `LinstorCluster` object and the
`LinstorSatelliteConfiguration` objects stay with the upstream manifest, as in v0.

## Before / After

**Before**

none

**After**

```cue
// linstor/module.cue
#config: {
	storageClasses: [Name=string & =~"^[a-z0-9]([-a-z0-9.]*[a-z0-9])?$"]: {
		storagePool!:            string & !=""
		placementCount:          int & >=1 | *1
		layerList:               string | *"drbd storage"
		allowRemoteVolumeAccess: "true" | "false" | *"false"
		fsType:                  "ext4" | "xfs" | *"ext4"
		isDefault:               bool | *false
		reclaimPolicy:           "Delete" | "Retain" | *"Retain"
		volumeBindingMode:       "WaitForFirstConsumer" | "Immediate" | *"WaitForFirstConsumer"
		allowVolumeExpansion:    bool | *true
	}
}

// linstor/components.cue
#components: {
	crds:           {res.#CRDs, ...}
	storageclasses: {exp.#Objects, ...}
}
```

Rendered objects: four CustomResourceDefinitions and one StorageClass per entry.

## Catalog contract

Requires `opmodel.dev/core@v2` v2.0.0-beta.4 and `opmodel.dev/catalogs/opm@v4` v4.6.0, the pins
every module on `main` carries today. The CRDs use the catalog `#CRDs` resource. The
StorageClasses use `#Objects` from `resources/v1alpha1`, because the catalog has no StorageClass
abstraction and `#Objects` is the catalog member for objects rendered as written with exact
names; it is not a `k8s-*` passthrough.

## Impact

- `linstor/`: new, `feat:`. No path major moves.
- The CRDs and StorageClasses share names with a v0-line install. Do not delete the v0 release to
  make room: deleting a CRD deletes every `LinstorCluster` and satellite object and the operator
  then removes the controller, CSI driver and satellites. Hand the objects over instead and keep
  every StorageClass parameter equal to the live class, because `parameters`, `reclaimPolicy`,
  `volumeBindingMode` and `provisioner` are immutable. See `linstor/DEPLOYMENT_NOTES.md`.
- The full CRD schemas turn on API-server validation that the trimmed v0 CRDs did not have; an
  existing object that does not fit is rejected on its next write.
- Deleting or pruning an instance leaves the four CRDs in place and deletes the StorageClasses;
  `kubectl delete -f` on the render would delete the CRDs. See "Deleting an instance" in
  `linstor/DEPLOYMENT_NOTES.md`.
- The operator's fail-closed StorageClass webhook rejects every StorageClass create and update in
  the cluster while the operator is down, so the install order is operator, then this module.
- An operator moving from the v0 module rewrites its values: the keys of `storageClasses` become
  the full class names and `storagePool` is required.

## Enhancement

None.
