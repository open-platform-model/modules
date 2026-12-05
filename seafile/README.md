# seafile

Self-hosted [Seafile](https://www.seafile.com/) Community Edition (file sync and share) on the OPM
v2 line (`opmodel.dev/catalogs/opm@v4` + `opmodel.dev/core@v2`; module path
`opmodel.dev/modules/seafile@v1`).

- **Upstream**: https://github.com/haiwen/seafile-docker
- **Default version**: `seafileltd/seafile-mc:11.0-latest` (a moving tag; pin a digest in production)

## What this module deploys

| Component | Kinds | Description |
|---|---|---|
| `seafile` | StatefulSet, Service, PersistentVolumeClaim, Secret, optional HTTPRoute | Seahub web UI and fileserver on :80, `/shared` volume. Init containers wait for MariaDB and patch `seahub_settings.py` for a TLS-terminating gateway. |
| `mariadb` | StatefulSet, Service, PersistentVolumeClaim, Secret | MariaDB 10.11 for the `ccnet_db`, `seafile_db` and `seahub_db` databases, `/var/lib/mysql` volume. |
| `memcached` | Deployment, Service | Memcached cache for Seahub, memory only. |

Object names are `<instance>-<component>`: instance `files` gives the Services `files-seafile`,
`files-mariadb` and `files-memcached`. A volume adds `-<volume>` (`files-seafile-data`,
`files-mariadb-db`) and a Secret adds `-<key>` (`files-seafile-env`, `files-mariadb-env`). The
Seafile container reaches MariaDB and Memcached through these names, which the module builds from
the instance name, so no value repeats it. A persistent claim cannot be renamed: pick the
instance name once.

TLS ends at the gateway in front of the HTTPRoute. The pod serves plain HTTP on port 80.

## Configuration

See `#config` in `module.cue`. Required fields have no default.

| Field | Default | Effect |
|---|---|---|
| `seafileServerHostname` | required | Public hostname (`SEAFILE_SERVER_HOSTNAME`) and the host in the https URLs written to `seahub_settings.py`. |
| `adminEmail` | required | Initial admin account. Used on first boot only. |
| `adminPassword` | required | Initial admin password. Used on first boot only. |
| `dbRootPassword` | required | MariaDB root password, shared by MariaDB and the Seafile server. |
| `storage.data.storageClass`, `storage.database.storageClass` | required | Storage class of each claim. Immutable once the claim is bound. |
| `storage.data.size`, `storage.database.size` | `100Gi`, `10Gi` | Claim size. Both claims are `ReadWriteOnce`. |
| `image`, `mariadbImage`, `memcachedImage`, `initImage` | `seafileltd/seafile-mc:11.0-latest`, `mariadb:10.11`, `memcached:1.6.18`, `busybox:1.37` | Images, each with `repository`, `tag`, `digest`, `pullPolicy`. |
| `cacheMemoryLimit` | `256` | Memcached memory in megabytes. |
| `timezone` | `Europe/Stockholm` | `TIME_ZONE` of the Seafile container. |
| `updateStrategy` | `RollingUpdate` | `RollingUpdate` or `OnDelete` for both StatefulSets. |
| `serviceType` | `ClusterIP` | Service type of the web UI. |
| `httpRoute` | unset | Gateway API HTTPRoute: `hostnames` and an optional `gatewayRef`. |
| `resources`, `mariadbResources` | unset | Requests and limits of the Seafile and MariaDB containers. |

The passwords are plain strings in `#config`. They end up in rendered Secrets, so keep the values
out of git: an encrypted values file, or injection when the instance is built.

```cue
values: {
	seafileServerHostname: "files.example.com"
	adminEmail:            "admin@example.com"
	adminPassword:         "<injected at build time>"
	dbRootPassword:        "<injected at build time>"
	storage: {
		data: {size: "100Gi", storageClass: "fast"}
		database: {size: "10Gi", storageClass: "fast"}
	}
	httpRoute: {
		hostnames: ["files.example.com"]
		gatewayRef: {name: "gateway", namespace: "gateway-system"}
	}
}
```

## Moving from the v0 module

The legacy module (`opmodel.dev/modules/seafile@v0`) rendered the same workload, Service and
claim names for a release of the same name, and an identical pod template apart from the
selector label and the way the passwords reach the containers. Read `DEPLOYMENT_NOTES.md` before
you apply this module over a running legacy release: the selector change blocks an in-place
apply, and deleting the legacy release deletes the claims.

## Not rendered

- A Secret named `<release>-seafile-secret` with the keys `admin-password` and `db-root-password`.
  The legacy module rendered it for its two workloads; nothing reads it here.
- Fields of the legacy `#config` with no effect: `releaseName` (derived from the instance name),
  `port`, `dbPort`, `cachePort` (fixed by the images), the `type` and `mountPath` of a storage
  entry (the claims are persistent and the paths are fixed by the images).
- A PodDisruptionBudget, pod anti-affinity, security contexts and an object-storage backend.
  Add them when a deployment needs them.
