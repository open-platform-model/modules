# metric_server

Kubernetes [Metrics Server](https://github.com/kubernetes-sigs/metrics-server) on the OPM v2
line (`opmodel.dev/catalogs/opm@v5` + `opmodel.dev/core@v1`; module path
`opmodel.dev/modules/metric_server@v1`). It serves the resource metrics API behind `kubectl top`
and HorizontalPodAutoscaler.

**Catalog 5:** from this version, a cluster with a `Platform` must have catalog 5
(`opmodel.dev/catalogs/opm@v5`) in it, and the controller must be 1.5.0 or newer. Without catalog 5
the new version is refused, and the application keeps running.

- **Upstream**: https://github.com/kubernetes-sigs/metrics-server
- **Default version**: `v0.8.1`

## What this module deploys

| Component | Kinds | Description |
|---|---|---|
| `server` | Deployment, Service, ServiceAccount | One container on 10250 with TCP probes, Service on 443. Non-root uid 1000, read-only root filesystem, no capabilities, `/tmp` as an emptyDir for the self-signed serving certificate. Linux nodes only, `system-cluster-critical`. |
| `rbac` | ClusterRole, ClusterRoleBinding | `system:metrics-server`: read nodes and pods, read the kubelet `nodes/metrics` and `nodes/stats` endpoints. |
| `registration` | APIService, ClusterRole, ClusterRoleBinding, RoleBinding | The `v1beta1.metrics.k8s.io` APIService, the `system:aggregated-metrics-reader` ClusterRole (aggregated into admin, edit and view), and bindings to the built-in `system:auth-delegator` ClusterRole and `extension-apiserver-authentication-reader` Role. |

Every object carries its upstream name; none embeds the instance name. A cluster has one metrics
API, so deploy one instance per cluster.

## Replacing a legacy-line install

Remove a v0-line install of metrics-server before the first apply: its auth-delegator and
auth-reader bindings share names with this module's but reference copied roles, and Kubernetes
refuses a `roleRef` change. See `DEPLOYMENT_NOTES.md`.

## Namespace

Upstream installs into `kube-system`, which is the usual choice. The APIService and the RBAC
subjects use the namespace the instance deploys into, so another namespace works. The
`extension-apiserver-authentication-reader` RoleBinding is always created in `kube-system`,
because the ConfigMap it reads lives there.

## Configuration

See `#config` in `module.cue`. Defaults equal the upstream manifest.

| Field | Default | Effect |
|---|---|---|
| `image.repository`, `image.tag`, `image.digest`, `image.pullPolicy` | `registry.k8s.io/metrics-server/metrics-server`, `v0.8.1`, none, `IfNotPresent` | Container image. |
| `replicas` | `1` | Replica count. Use 2 or more for a highly available metrics API. |
| `kubeletInsecureTLS` | `false` | Adds `--kubelet-insecure-tls`. See below. |
| `metricResolution` | `15s` | `--metric-resolution`, how often each kubelet is scraped. |
| `resources` | requests cpu `100m`, memory `200Mi` | Requests and limits. Upstream sets the same requests and no limits. |

### kubeletInsecureTLS

Kubelets on clusters with self-signed serving certificates (home labs, bare metal) fail the
scrape unless certificate verification is skipped. Set `kubeletInsecureTLS: true` there. The
scrape still authenticates with a bearer token, but anyone who can intercept traffic on the node
network could read it, so leave it `false` where kubelet serving certificates are CA-signed.

```cue
values: {
	kubeletInsecureTLS: true
	replicas:           1
	resources: {
		requests: {cpu: "100m", memory: "200Mi"}
		limits: {cpu: "200m", memory: "256Mi"}
	}
}
```

## Not rendered

- HTTPS `/readyz` and `/livez` probes. Upstream uses them, and the catalog probe schema has no
  `scheme` field, so the module sets TCP liveness and readiness probes on port 10250 instead. A
  follow-up switches to the HTTPS endpoints once `#ProbeSchema` gains `scheme`.
- A PodDisruptionBudget and pod anti-affinity. Set `replicas` for availability; add them when a
  deployment needs them.
