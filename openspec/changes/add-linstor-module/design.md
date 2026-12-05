## Context

New directory `linstor/` (`cue.mod/module.cue`, `identity/identity.cue`, `module.cue`,
`components.cue`, `crds_data.cue`, `crds/`, `README.md`, `DEPLOYMENT_NOTES.md`) plus the two
release-please files. The CRD component follows `k8up/`: vendored YAML under `crds/`, converted
with `cue import` into `crds_data.cue`, and mapped into the catalog `#CRDs` resource. The
StorageClasses use the `#Objects` resource as `metric_server/` does for its registration objects.

## Goals / Non-Goals

**Goals:**
- Render StorageClasses whose name, provisioner, parameters, reclaim policy, binding mode and
  expansion flag equal what the v0 module rendered, so a cutover changes nothing in the cluster.
- Render CRD specs equal to the upstream operator release.

**Non-Goals:**
- The operator runtime, `LinstorCluster` and `LinstorSatelliteConfiguration` objects. They carry
  release-coupled certificate generation and site data; no consumer asks for them here (Principle
  V). `#Objects` can render them in a later version.

## Decisions

- The map key is the exact StorageClass name: a name is permanent once a volume carries it, so it
  must not depend on the instance name.
- Full upstream CRD schemas instead of the v0 permissive ones, as `k8up/` does: the API server
  validates the objects even where the operator's webhook is down.
- `storagePool` is required, with no default: a default pool name that exists on no node is a
  silent misconfiguration.
- The single-default rule is a CUE constraint in `#config` instead of a comment.

## Research & Decisions

### Rendered comparison with the v0 module
**Context**: the v0 module is what produced the live StorageClasses.
**Explored**: a render of this module with values equal to the v0 release against the v0
component code, and the rendered CRD specs against the upstream release manifest.
**Decision**: every StorageClass parameter equals the v0 render; the four CRD specs equal the
upstream specs exactly.
**Rationale**: `storageClassName` and the StorageClass parameters are immutable.

## Risks / Trade-offs

- Full CRD schemas are stricter than the trimmed live ones -> documented in Impact; validate
  existing objects first.
- The operator webhook blocks StorageClass writes while it is down -> install order documented.

## Durable decisions

- The exact-name rule, the scope boundary, the cutover hazards and what deleting an instance
  leaves behind land in `linstor/DEPLOYMENT_NOTES.md`, written in sections 1 and 2.
- The `#Objects` shape (used by `metric_server/` and `linstor/`) and the vendored-CRD shape (used
  by five modules) land in `DESIGN_PATTERNS.md` as sections 14 and 15, task 2.2.
