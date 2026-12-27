# Istio Ambient Deployment Notes

## Upgrade to 2.3.0 (Istio 1.32.0)

The default of `image.tag` moves from 1.30.5 to 1.32.0, and the CRDs, the injector templates and the
RBAC rules move with it. Three things to know:

- **From Istio 1.30:** this skips 1.31. Istio supports an upgrade in place over one minor version only.
  Read the upgrade notes of 1.31 and 1.32, and expect a restart of istiod, `istio-cni-node` and
  ztunnel. The connections of the pods in the mesh drop for a moment when ztunnel restarts.
- **The images come from `docker.io/istio`.** `registry.istio.io/release`, the default until 2.2.0, no
  longer serves them, not 1.30.5 either (checked on 2026-12-27). Remove that value from `image.hub`.
- **From `opmodel.dev/modules/istio_ambient@v1` 1.2.0,** which runs Istio 1.32.0 already: no pod
  restarts. The labels change, and `maxSurge` of istiod goes from 25% to 100%.

## Three workload names are external contracts

| Component | Rendered name | Why it is fixed | Set at |
| --- | --- | --- | --- |
| `istiod` | `istiod` | Mesh discovery identity; the mesh ConfigMap embeds it (`_istiodExposeName`) | `components_control_plane.cue`, `metadata: resourceName:` |
| `istio-cni` | `istio-cni-node` | The CNI plugin's failsafe matches on this DaemonSet name; a mismatch deadlocks the node | `components_dataplane.cue`, `metadata: resourceName:` |
| `ztunnel` | `ztunnel` | Node-local proxy the control plane addresses by name | `components_dataplane.cue`, `metadata: resourceName:` |

Each is asserted, not trusted: `_istiodResourceName` and `_cniResourceName` unify
`#components.<id>.#names.resourceName` with the literal, so a drift fails `cue vet`.
`#names` is the value the transformers read, which is why the guard targets it rather than
the input field. Both guards resolve to concrete strings without an instance only because the
overrides are explicit; `task vet CONCRETE=true` is the gate that proves they are not passing
vacuously.

Migrated 2026-08-28 from `traits_workload.#ResourceName` (`spec.resourceName`) to
`metadata.resourceName` (catalog 2.0.0-alpha.7, enhancement 0019, where transformers read `#component.#names` for the primary object, change
`istio-ambient-resource-name`). Every rendered name is unchanged.

## istiod: `#names.dns.*` now follows the override

With the trait, `#names.dns.short` stayed `istio-istiod` (instance-prefixed) while the
Deployment was `istiod`; with `metadata.resourceName` the whole `#names` projection follows
the override, so `dns.short` is `istiod`. Nothing in the module reads `#ctx` or `dns.*`, and the
Service name is set explicitly (`spec: expose: name: "istiod"`), so no rendered value moved.
A future author who removes the explicit `expose.name` now gets `istiod` (correct) where they
previously would have got `istio-istiod`.

## Kernel render diff: pending a catalog fix

`opm module build ./istio_ambient --name istio -n istio-system --platform <alpha.7 pin>` fails
in `catalogs/opm/transformers/role-transformer` on the `istio-cni` ClusterRole: a plain
resource rule is left as an unresolved `#PolicyRuleSchema` disjunction
(`_k8sRules.0.resourceNames` incomplete), reproduced at alpha.6 and alpha.7. The migration
therefore landed on the `cue vet -c` gate. When the `catalog_opm` fix is published, render
before (trait, alpha.7) and after and record the empty diff here.
