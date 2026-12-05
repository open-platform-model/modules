# metric_server — Deployment Notes

## One instance per cluster, with exact object names

The APIService `v1beta1.metrics.k8s.io` is cluster-scoped and names the Service
`metrics-server`, so a cluster can have one instance. The Deployment, Service and ServiceAccount
therefore use `metadata: resourceName: "metrics-server"` and explicit names, and a guard at the
bottom of `components.cue` asserts the rendered Deployment name. The default instance-prefixed
names would put a different name in the APIService than the Service carries.

## Namespace comes from the runtime context

The APIService `service.namespace` and the RBAC subject namespaces read
`#ctx.instance.namespace`, so the namespace is never authored twice. `components.cue` declares
the slot `#ctx: instance: namespace: string` because a field of the embedded `m.#Module` is not
in lexical scope in the package.

## Registration objects are written as upstream names them

The APIService and the aggregated reader ClusterRole have no catalog abstraction, so the
`registration` component uses the catalog's `#Objects` resource, which renders each object as
written. The two bindings point at the built-in `system:auth-delegator` ClusterRole and
`extension-apiserver-authentication-reader` Role rather than copying their rules into a custom
role: a copy drifts from the built-in one, and the auth-reader copy had to grant read on every
ConfigMap in `kube-system`. The auth-reader RoleBinding carries `metadata.namespace:
"kube-system"` explicitly, because `#Objects` otherwise defaults to the instance namespace.

## insecureSkipTLSVerify on the APIService

Upstream's manifest sets `insecureSkipTLSVerify: true` on the APIService because metrics-server
generates a self-signed serving certificate. The module keeps it. Serving a CA-signed certificate
needs a `caBundle` and a certificate source, which `#config` does not model.

## Replacing a legacy-line install

Remove a v0-line install of metrics-server before the first apply of this module. Its
ClusterRoleBinding `metrics-server:system:auth-delegator` and RoleBinding
`metrics-server-auth-reader` carry the same names this module renders, but their `roleRef`
points at copied roles, and Kubernetes refuses a `roleRef` change on an existing binding. The
ServiceAccount `metrics-server` and the ClusterRole and binding `system:metrics-server` are also
shared, so the old release would keep fighting this one over them. Delete the old release (and
the copied `metrics-server:system:auth-delegator` ClusterRole and `metrics-server-auth-reader`
Role it leaves behind), then apply.

## Probes are TCP until the catalog gains an HTTPS scheme

Upstream probes `/readyz` and `/livez` over HTTPS. The catalog `#ProbeSchema` has no `scheme`
field, so the module sets TCP checks on the secure port (10250): readiness with a 20s initial
delay, and liveness. When the schema gains `scheme`, switch to the upstream HTTPS endpoints.
