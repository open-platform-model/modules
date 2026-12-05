## Context

New directory `metric_server/` (`cue.mod/module.cue`, `identity/identity.cue`, `module.cue`,
`components.cue`, `README.md`, `DEPLOYMENT_NOTES.md`) plus the two release-please files. The
module follows the shape of `metallb/` and `istio_ambient/`: a stateless workload with the
`resourceName` override pattern from `DESIGN_PATTERNS.md` section 12 (exact names) and the
`#Role` resource for RBAC. It deviates from no pattern.

## Goals / Non-Goals

**Goals:**
- A module whose defaults render the upstream v0.8.1 manifest, including its resource requests.
- Every option the v0 module's operators set stays configurable: image, replicas,
  `kubeletInsecureTLS`, `metricResolution`, resources.

**Non-Goals:**
- HTTPS probes (blocked by the catalog), a PodDisruptionBudget, anti-affinity, a CA-signed
  serving certificate. None has a consumer yet (Principle V).

## Decisions

- Exact object names, one instance per cluster: the APIService names the Service, and a cluster
  has one `v1beta1.metrics.k8s.io`.
- The namespace is read from `#ctx.instance.namespace` through a re-declared slot
  `#ctx: instance: namespace: string`, not a second `#config.namespace` field.
- Built-in roles are bound, not copied: the two bindings reference `system:auth-delegator` and
  `extension-apiserver-authentication-reader`.
- `kubeletInsecureTLS` defaults to `false`, matching upstream.

## Research & Decisions

### Rendered comparison with the v0 module
**Context**: the v0 module is the behaviour operators run today.
**Explored**: a render of the v0 module and a render of this one, object by object.
**Decision**: keep every container arg, port, resource, security context and RBAC rule of v0;
add the Service, APIService and aggregated reader role that v0 left to a manual step; drop the
unread `ha` field.
**Rationale**: the metrics API does not work without the Service and the APIService.

## Risks / Trade-offs

- The Deployment name differs from v0 -> documented in Impact; replace rather than patch.
- TCP probes only -> a pod that accepts connections but cannot serve the API is Ready; the APIService reports it as unavailable.

## Durable decisions

- The one-instance exact-name rule, the `#ctx` slot and the `#Objects` registration objects
  land in `metric_server/DEPLOYMENT_NOTES.md`, written in section 1.
