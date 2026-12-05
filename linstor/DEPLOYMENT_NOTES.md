# linstor — Deployment Notes

## Scope: CRDs and StorageClasses only

The operator runtime, the `LinstorCluster` object and the `LinstorSatelliteConfiguration` objects
are installed from the upstream operator manifest, not from this module. The runtime carries a
certificate generator, a fail-closed webhook and an image list tied to each operator release, and
the objects carry node-specific data (storage pool backing, platform patches) that belongs to the
site. The catalog's `#Objects` resource could render the `LinstorCluster` and satellite
configuration objects in a later version; nothing in the catalog blocks it.

## StorageClass names are the map keys

Each StorageClass is rendered as written, with `metadata.name` equal to the key of
`#config.storageClasses`. A PersistentVolume keeps the class name it was provisioned with and
`storageClassName` on a claim is immutable, so a name is never derived from the instance name.
The legacy v0 module named each class `<release>-<key>`; to keep a v0 class name, use the full
name as the key.

## The default class is checked in CUE

A cluster with two default StorageClasses leaves claims without a class ambiguous. `#config`
rejects two entries with `isDefault: true` at render time. A default that lives on a class not
rendered by this instance is not seen.

## Install order and the admission webhook

The operator's `vstorageclass.kb.io` webhook is fail-closed and matches every StorageClass create
and update in the cluster, not only `linstor.csi.linbit.com` ones. It does not serve until the
four CRDs exist, because the controller-manager crash-loops with "if kind is a CRD, it should be
installed before calling Start" without them. So:

Apply the operator runtime, then this module. On a fresh cluster the operator starts only after
the CRDs exist, so the StorageClasses of the first apply fail with "connection refused". Apply
again once the operator is Ready. While the operator is down, no StorageClass in the cluster can
be created or changed.

## Full CRD schemas replace trimmed ones

The legacy v0 module installed the four CRDs with `x-kubernetes-preserve-unknown-fields: true`
and no field schema, so the API server validated nothing and kept unknown fields. This module
ships the full upstream schemas. Rendered CRD specs equal the upstream `v2.10.7` CRD specs.

Differences from the v0 render, and from the live CRDs if only v0 wrote them: the full schema
replaces the preserve-unknown-fields stub; `additionalPrinterColumns` and the
`controller-gen.kubebuilder.io/version: v0.18.0` annotation are added; the v0 labels
(`module-release.opmodel.dev/*`, `app.kubernetes.io/component: storage`) are replaced by the v2
labels. Confirm on the cluster with `kubectl get crd <name> -o yaml` (labels, annotations,
`managedFields`) whether the upstream manifest's CRDs were ever applied.

On a cluster that carries the trimmed CRDs, applying this module turns structural validation on:
objects written afterwards have unknown fields pruned, and an existing object that does not fit
the schema is rejected on its next write. The full schemas also add defaults that appear on
existing objects after the swap, for example `LinstorSatellite.spec.deletionPolicy: Retain` and
the `evacuationStrategy` timeouts. Export every existing piraeus.io object (`LinstorCluster`,
`LinstorSatelliteConfiguration`, `LinstorSatellite`, `LinstorNodeConnection`) and validate it
offline, or in a test cluster that has these CRDs. A server-side dry run against a cluster that
still has the trimmed CRDs passes vacuously. Do this before the first apply.

## Replacing a legacy-line install

The legacy release owns the same four CRDs and the same StorageClasses. Two things follow.

- Never delete the legacy release to make room. Deleting a CustomResourceDefinition deletes every
  custom resource of that kind, which here removes the `LinstorCluster` and satellite objects and
  makes the operator tear down the controller, the CSI driver and the satellites. Volumes on the
  backing pools survive, but the cluster loses storage until it is rebuilt. Hand the objects over
  instead: stop managing them from the legacy release without deleting them, and apply this
  module over them.
- The StorageClass objects keep their names, so existing claims and volumes are untouched. Keep
  every parameter, `reclaimPolicy` and `volumeBindingMode` equal to the live class; a difference is
  refused by the API server because those fields are immutable. Compare the rendered objects with
  `kubectl get storageclass -o yaml` before the first apply.

Ownership labels differ between the two lines. The first apply by the new tooling relabels the
objects; it does not recreate them.

## Deleting an instance

OPM never deletes a CustomResourceDefinition. Deleting an instance of this module leaves the four
piraeus.io CRDs in place and lists them as left behind. Delete them by hand only after every
`LinstorCluster`, `LinstorSatelliteConfiguration`, `LinstorSatellite` and `LinstorNodeConnection`
object is gone and the operator has removed the storage layer. Deleting a CRD deletes every
object of its kind.

Never delete the rendered manifests with `kubectl delete -f`: that deletes the CRDs.

Instance delete and prune do delete the StorageClasses, the default class included. Bound volumes
keep working, but new claims of that class, and claims with no class when it was the default, stay
Pending until the class exists again. Removing or renaming a key in `storageClasses` prunes that
class on the next apply and breaks provisioning and expansion for its claims.
