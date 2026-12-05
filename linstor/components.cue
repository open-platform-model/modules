// Components for the LINSTOR module.
//
// Two components:
//   crds           — the four piraeus.io CustomResourceDefinitions
//                    (LinstorCluster, LinstorNodeConnection,
//                    LinstorSatelliteConfiguration, LinstorSatellite), with the
//                    full upstream schemas from crds_data.cue
//   storageclasses — one linstor.csi.linbit.com StorageClass per entry of
//                    #config.storageClasses
//
// The operator runtime and the LinstorCluster and LinstorSatelliteConfiguration
// objects are not components: see module.cue.
package linstor

import (
	res "opmodel.dev/catalogs/opm/resources/v1beta1"
	exp "opmodel.dev/catalogs/opm/resources/v1alpha1"
)

#components: {

	/////////////////////////////////////////////////////////////////
	//// CRDs — piraeus.io CustomResourceDefinitions
	////
	//// Installs the four Piraeus CRDs so the cluster accepts
	//// LinstorCluster, LinstorNodeConnection, LinstorSatelliteConfiguration
	//// and LinstorSatellite objects. The operator reconciles them into the
	//// LINSTOR controller, satellites and CSI driver. All four are
	//// cluster-scoped.
	/////////////////////////////////////////////////////////////////

	crds: {
		res.#CRDs

		let _rawCrds = {
			"linstorclusters.piraeus.io":                #piraeus_io_linstorclusters
			"linstornodeconnections.piraeus.io":         #piraeus_io_linstornodeconnections
			"linstorsatelliteconfigurations.piraeus.io": #piraeus_io_linstorsatelliteconfigurations
			"linstorsatellites.piraeus.io":              #piraeus_io_linstorsatellites
		}

		spec: crds: {
			for crdName, raw in _rawCrds {
				(crdName): {
					// controller-gen stamps its version here. Carried through so a
					// vendored CRD stays byte-identical to its source manifest.
					if raw.metadata.annotations != _|_ {
						annotations: raw.metadata.annotations
					}
					group: raw.spec.group
					names: {
						kind:   raw.spec.names.kind
						plural: raw.spec.names.plural
						if raw.spec.names.listKind != _|_ {
							listKind: raw.spec.names.listKind
						}
						if raw.spec.names.singular != _|_ {
							singular: raw.spec.names.singular
						}
					}
					scope: raw.spec.scope
					versions: [for v in raw.spec.versions {
						name:    v.name
						served:  v.served
						storage: v.storage
						if v.schema != _|_ {
							schema: v.schema
						}
						if v.subresources != _|_ {
							subresources: v.subresources
						}
						if v.additionalPrinterColumns != _|_ {
							additionalPrinterColumns: v.additionalPrinterColumns
						}
					}]
				}
			}
		}
	}

	/////////////////////////////////////////////////////////////////
	//// StorageClasses — the claim entrypoints, one per storage pool
	////
	//// Rendered as written, so each object carries exactly the key of
	//// #config.storageClasses as its name. The parameters select the
	//// LINSTOR storage pool, replica count, layer stack and filesystem.
	//// The operator's fail-closed vstorageclass.kb.io webhook validates
	//// every StorageClass create and update in the cluster, so the
	//// operator must be running before these are applied.
	/////////////////////////////////////////////////////////////////

	storageclasses: {
		exp.#Objects

		spec: objects: {
			for _scName, _sc in #config.storageClasses {
				(_scName): {
					apiVersion: "storage.k8s.io/v1"
					kind:       "StorageClass"
					if _sc.isDefault {
						metadata: annotations: "storageclass.kubernetes.io/is-default-class": "true"
					}
					provisioner:          "linstor.csi.linbit.com"
					reclaimPolicy:        _sc.reclaimPolicy
					volumeBindingMode:    _sc.volumeBindingMode
					allowVolumeExpansion: _sc.allowVolumeExpansion
					parameters: {
						"linstor.csi.linbit.com/storagePool":             _sc.storagePool
						"linstor.csi.linbit.com/placementCount":          "\(_sc.placementCount)"
						"linstor.csi.linbit.com/layerList":               _sc.layerList
						"linstor.csi.linbit.com/allowRemoteVolumeAccess": _sc.allowRemoteVolumeAccess
						"csi.storage.k8s.io/fstype":                      _sc.fsType
					}
				}
			}
		}
	}
}
