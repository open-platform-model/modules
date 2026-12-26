# metallb

MetalLB bare metal load-balancer for Kubernetes, on the OPM v2 line
(`opmodel.dev/catalogs/opm@v5` + `opmodel.dev/core@v1`; module path
`opmodel.dev/modules/metallb@v3`).

**Catalog 5:** from this version, a cluster with a `Platform` must have catalog 5
(`opmodel.dev/catalogs/opm@v5`) in it, and the controller must be 1.5.0 or newer. Without catalog 5
the new version is refused, and the application keeps running.

Deploys the MetalLB controller and speaker alongside all required CRDs, cluster-wide RBAC,
and the `metallb-system` namespace (exact name, PSS-privileged labels). After deployment,
configure MetalLB by creating `IPAddressPool` and advertisement CRs in the same namespace —
pools are deliberately **not** part of this module.

- **Upstream**: https://metallb.io
- **GitHub**: https://github.com/metallb/metallb
- **API reference**: https://metallb.universe.tf/apis/
- **Default version**: `v0.16.1`

---

## What this module deploys

| Component | Kind | Description |
|---|---|---|
| `namespace` | Namespace | `metallb-system`, exact name, all three PSS labels `privileged` (speaker violates baseline PSS) |
| `crds` | 9 × CustomResourceDefinition | All MetalLB CRD types, vendored from upstream v0.16.1 |
| `controller` | Deployment | IP address assignment controller (`--webhook-mode=disabled`) |
| `speaker` | DaemonSet | Per-node L2 announcement daemon (hostNetwork, root, NET_RAW) |
| `controller-rbac` / `controller-role` | ClusterRole/Role + bindings | Controller permissions (memberlist Secret, rendered or referenced, + Deployment scoped via `resourceNames`) |
| `speaker-rbac` / `speaker-role` | ClusterRole/Role + bindings | Speaker permissions (memberlist Secret scoped; controller SA is a second subject on the role binding) |

The speaker's memberlist gossip key comes from one of two sources. With `speaker.memberlistKey`
the module renders it as the Secret `{instance}-speaker-memberlist`. With
`speaker.memberlistSecretRef` the module renders no Secret and mounts an existing one.

## v0.16.1 notes (vs the legacy v0.15.3 module)

- Metrics are HTTPS-only on port **9120** (port name `metricshttps`); the old 7472 port and the
  controller's unused 9443 webhook port are gone.
- Controller liveness/readiness probes hit `/healthz` / `/readyz` on **17472**. Speaker probes
  are omitted: upstream probes them via `host: 127.0.0.1`, which the catalog `#ProbeSchema`
  cannot express.
- Both ClusterRoles carry `tokenreviews`/`subjectaccessreviews` create (native metrics authn/authz).
- The dead `validatingwebhookconfigurations` grant was dropped (webhook mode is disabled); the
  CRD grant keeps only `list,watch`.
- Speaker `--host=0.0.0.0` and `METALLB_DEPLOYMENT` embellishments were dropped (not in the chart);
  controller gained `METALLB_POD_NAME`.

## ⚠ Instance naming

RBAC `resourceNames` scoping references the **rendered** object names
(`metallb-controller`, and `metallb-speaker-memberlist` when the key comes from
`speaker.memberlistKey`), which embed the ModuleInstance name. With
`speaker.memberlistSecretRef` the memberlist entry is the referenced Secret's name instead.
Deploy as an instance named exactly `metallb` in namespace `metallb-system`.

## Configuration

See `#config` in `module.cue`: `image{repository,tag,digest,pullPolicy}`,
`controller{logLevel,replicas,resources?}`,
`speaker{logLevel,resources?,memberlistKey?,memberlistSecretRef?}`.

### Memberlist key

Set exactly one of `speaker.memberlistKey` and `speaker.memberlistSecretRef`. Setting both, or
neither, fails at build.

**From a value.** `speaker.memberlistKey` is a plain string; OPM renders and manages the Secret
`{instance}-speaker-memberlist` from it:

```cue
speaker: memberlistKey: "<generated key>"
```

Generate a memberlist key with:

```bash
head -c 128 /dev/urandom | base64 | tr -d '\n'
```

The value is stored in the instance values and in the rendered Secret.

**From an existing Secret.** `speaker.memberlistSecretRef.name` names a Secret that exists in the
speaker's namespace before the apply. OPM renders no memberlist Secret, takes no key value, and
mounts the named Secret. Use this when the key is created outside OPM (SOPS, a secret operator,
`kubectl`), so that no secret value lands in the instance values:

```cue
speaker: memberlistSecretRef: name: "metallb-memberlist"
```

The Secret holds the gossip key under the data key `secretkey`, the key upstream MetalLB uses and
the file name the speaker reads. Only that key is mounted. The speaker pod does not start while
the Secret or the key is missing. Create it first, for example:

```bash
kubectl -n metallb-system create secret generic metallb-memberlist \
  --from-literal=secretkey="$(head -c 128 /dev/urandom | base64 | tr -d '\n')"
```

Moving an applied instance from `memberlistKey` to `memberlistSecretRef`: see
`DEPLOYMENT_NOTES.md`.

## Re-vendoring CRDs

`crds_data.cue` is generated from `crds/*.yaml` (upstream `config/crd/bases` at the pinned tag):
download the 9 YAML files, then wrap each `cue import`ed file in a `#metallb_io_<name>` definition
(see the header comment in `crds_data.cue`).
