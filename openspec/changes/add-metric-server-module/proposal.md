## Why

Kubernetes clusters need a metrics API for `kubectl top` and HorizontalPodAutoscaler, and the
v2 line has no module for it. The legacy v0 train carries a `metric_server` module that
renders only the Deployment and RBAC and leaves the Service and the APIService to a manual
step, so a cluster that installs it gets no working metrics API. Operators moving off the v0
train need a v2-line module they can deploy as is.

## What Changes

**New module directory `metric_server/` (release class `feat:`):** a port of the v0 module to
core v2 and catalog v4, with the missing objects added.

- `server` component: the metrics-server Deployment, its Service (443 to 10250) and
  ServiceAccount, with exact upstream names.
- `rbac` component: the `system:metrics-server` ClusterRole and binding.
- `registration` component: the `v1beta1.metrics.k8s.io` APIService, the
  `system:aggregated-metrics-reader` ClusterRole, and bindings to the built-in
  `system:auth-delegator` ClusterRole and `extension-apiserver-authentication-reader` Role.
- Registered in `release-please-config.json` and `.release-please-manifest.json` at `1.0.0`.

Path major: the module publishes as `opmodel.dev/modules/metric_server@v1`. The legacy train
publishes this path at `v0` and the `v1` train never published it, so the cross-train major
separation rule holds.

**Not carried over:** the v0 `ha` field. It was never read by a component, so exposing it
would promise anti-affinity the module does not render. `replicas` covers availability.

## Before / After

**Before**

none

**After**

```cue
// metric_server/module.cue
#config: {
	image: res.#Image & {
		repository: string | *"registry.k8s.io/metrics-server/metrics-server"
		tag:        string | *"v0.8.1"
		digest:     string | *""
	}
	replicas:           int & >=1 | *1
	kubeletInsecureTLS: bool | *false
	metricResolution:   string & =~"^[0-9]+(ms|s|m)$" | *"15s"
	resources:          res.#ResourceRequirementsSchema & {requests: {cpu: *"100m", memory: *"200Mi"}}
}

// metric_server/components.cue
#components: {
	server: {bp.#StatelessWorkload, res.#Volumes, res.#ServiceAccount, tr.#Expose, ...}
	rbac: {res.#Role, ...}
	registration: {exp.#Objects, ...}
}
```

Rendered objects: Deployment, Service, ServiceAccount, 2 ClusterRoles, 2 ClusterRoleBindings,
RoleBinding and APIService, all with upstream names.

## Catalog contract

Requires `opmodel.dev/core@v2` v2.0.0-beta.4 and `opmodel.dev/catalogs/opm@v4` v4.6.0, the pins
every module on `main` carries today. No `task deps:update` is needed first. The module uses
`#Objects` from `resources/v1alpha1` for the APIService and the aggregated reader ClusterRole,
which the catalog has no abstraction for; that is the catalog member for objects rendered as
written, not a `k8s-*` passthrough. Upstream's HTTPS `/readyz` and `/livez` probes cannot be
expressed because `#ProbeSchema` has no `scheme` field, so the module sets TCP probes on port
10250. Switching to the HTTPS endpoints waits on a catalog `scheme` field and is a follow-up.

## Impact

- `metric_server/`: new, `feat:`. No path major moves.
- `kubeletInsecureTLS` defaults to `false`, the upstream behaviour. An operator with
  self-signed kubelet certificates sets it to `true`.
- Remove a v0-line install before the first apply. Its auth-delegator and auth-reader bindings
  share names with this module's but reference copied roles, and Kubernetes refuses a `roleRef`
  change; the ServiceAccount and `system:metrics-server` objects are shared too. Delete the old
  release, and the copied ClusterRole and Role it leaves behind, then apply.
- An operator moving from the v0 module: the Deployment is now named `metrics-server`, where
  v0 named it `metrics-server-server`. A Deployment selector is immutable, so replace the old
  Deployment rather than patching it.

## Enhancement

None.
