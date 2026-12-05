// Package linstor defines the LINSTOR (Piraeus) storage module.
// Installs the four piraeus.io CustomResourceDefinitions and one
// linstor.csi.linbit.com StorageClass per configured entry:
// - module.cue:     metadata and config schema
// - components.cue: component definitions (the catalog CRDs resource and the
//                   v1alpha1 #Objects resource)
//
// Upstream: https://github.com/piraeusdatastore/piraeus-operator
// Pinned CRDs: piraeus-operator v2.10.7 (LINSTOR v1.33.3, linstor-csi v1.11.2).
//
// Scope: CRDs and StorageClasses only. The operator runtime (controller-manager
// and gencert Deployments, validating webhook, image-config ConfigMap, RBAC) and
// the LinstorCluster and LinstorSatelliteConfiguration objects, including the
// storage pool definitions, are installed separately from the upstream operator
// manifest. The operator carries a runtime certificate generator and a
// fail-closed admission webhook coupled to each operator release, so it is not
// retyped here.
//
// StorageClass names: the key of #config.storageClasses is the exact
// StorageClass name. PersistentVolumeClaims reference a StorageClass by name
// and a PersistentVolume keeps it, so the name is never derived from the
// instance name.
package linstor

import (
	id "opmodel.dev/modules/linstor/identity"
	m "opmodel.dev/core@v2"
)

// Module definition
m.#Module

// Module metadata — modulePath is the COMPLETE CUE module path including the
// major, byte-identical to cue.mod's module field and identity/identity.cue;
// fqn/registryPath/uuid derive from it.
metadata: {
	name:        "linstor"
	modulePath:  id.ModulePath
	version:     id.Version
	description: "LINSTOR (Piraeus) replicated block storage: the piraeus.io CRDs and linstor.csi.linbit.com StorageClasses; the operator runtime is installed separately"
}

// Schema only.
#config: {
	// StorageClasses, one linstor.csi.linbit.com StorageClass per entry. The
	// key is the exact StorageClass name (for example "linstor-storage").
	// At most one entry sets isDefault.
	storageClasses: [Name=string & =~"^[a-z0-9]([-a-z0-9.]*[a-z0-9])?$"]: #storageClassConfig

	// A cluster has one default StorageClass; two would make claims without a
	// class ambiguous.
	_defaultCount: len([for _, sc in storageClasses if sc.isDefault {sc}]) & <=1
}

// Per-StorageClass configuration. Provisioner, parameters, reclaimPolicy and
// volumeBindingMode are immutable on an existing StorageClass: changing one
// means deleting and recreating the class, and existing volumes keep the old
// values.
#storageClassConfig: {
	// LINSTOR storage pool name. Must match a pool defined on the satellites
	// (a storagePools entry of a LinstorSatelliteConfiguration).
	storagePool!: string & !=""

	// Number of volume replicas LINSTOR places across nodes. 1 on a single
	// node: replication needs a second node.
	placementCount: int & >=1 | *1

	// LINSTOR layer stack. "drbd storage" puts DRBD on top of the backing
	// storage (replication capable); "storage" is the plain backing storage
	// with no DRBD.
	layerList: string | *"drbd storage"

	// Allow a volume to be accessed from a node that holds no replica
	// (diskless attach over the network). A string because the CSI parameter
	// is one.
	allowRemoteVolumeAccess: "true" | "false" | *"false"

	// Filesystem laid down on the volume (parameter csi.storage.k8s.io/fstype).
	fsType: "ext4" | "xfs" | *"ext4"

	// Mark as the cluster default StorageClass.
	isDefault: bool | *false

	// What happens to a PersistentVolume when its claim is deleted.
	reclaimPolicy: "Delete" | "Retain" | *"Retain"

	// WaitForFirstConsumer places the volume on the node that runs the pod.
	volumeBindingMode: "WaitForFirstConsumer" | "Immediate" | *"WaitForFirstConsumer"

	// Allow claims of this class to grow after creation.
	allowVolumeExpansion: bool | *true
}

// debugValues exercises the full #config surface for local `cue vet` / `cue eval`:
// a two-tier layout, a default class on a plain pool and a non-default class on
// a second pool, so both the default-class annotation and the map are covered.
// example-fast deliberately sets non-default enum values (xfs, Delete, Immediate,
// allowVolumeExpansion false) to exercise every branch.
debugValues: {
	storageClasses: {
		"example-bulk": {
			storagePool:             "bulk-pool"
			placementCount:          1
			layerList:               "storage"
			allowRemoteVolumeAccess: "false"
			fsType:                  "ext4"
			isDefault:               true
			reclaimPolicy:           "Retain"
			volumeBindingMode:       "WaitForFirstConsumer"
			allowVolumeExpansion:    true
		}
		"example-fast": {
			storagePool:             "fast-pool"
			placementCount:          1
			layerList:               "storage"
			allowRemoteVolumeAccess: "false"
			fsType:                  "xfs"
			isDefault:               false
			reclaimPolicy:           "Delete"
			volumeBindingMode:       "Immediate"
			allowVolumeExpansion:    false
		}
	}
}
