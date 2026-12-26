# seafile

Self-hosted [Seafile](https://www.seafile.com/) Community Edition (file sync and share) on the OPM
v2 line (`opmodel.dev/catalogs/opm@v5` + `opmodel.dev/core@v1`; module path
`opmodel.dev/modules/seafile@v3`).

**Upgrade from 2.x:** move both disks before you take 3.0.0. See
[DEPLOYMENT_NOTES.md](DEPLOYMENT_NOTES.md).

- **Upstream**: https://github.com/haiwen/seafile-docker
- **Default version**: `seafileltd/seafile-mc:11.0-latest` (a moving tag; pin a digest in production)

## Secrets: referenced, not rendered

This module renders no Secret and takes no password. The two containers read their passwords from
Secrets that **must exist in the instance's namespace before the apply**. A pod does not start
while its Secret is missing, and a missing key leaves the variable unset. The instance values are stored in the cluster, so no password
may appear in them. Create the Secrets with a tool of your choice (SOPS, a secret operator,
`kubectl create secret`).

| Slot (`secretNames.<slot>`) | Default Secret name | Keys | Read by |
|---|---|---|---|
| `seafileEnv` | `<instance>-seafile-env` | `DB_ROOT_PASSWD`, `SEAFILE_ADMIN_PASSWORD` | container `seafile` (`envFrom`) |
| `mariadbEnv` | `<instance>-mariadb-env` | `MARIADB_ROOT_PASSWORD` | container `mariadb` (`envFrom`) |

`DB_ROOT_PASSWD` and `MARIADB_ROOT_PASSWORD` hold the same MariaDB root password. The admin
password stays out of the MariaDB container because the two Secrets are separate. Set
`secretNames.<slot>` to use an existing Secret with another name.

## What this module deploys

| Component | Kinds | Description |
|---|---|---|
| `seafile` | StatefulSet with one claim, Service, optional HTTPRoute | Seahub web UI and fileserver on :80, `/shared` volume. Init containers wait for MariaDB and patch `seahub_settings.py` for a TLS-terminating gateway. |
| `mariadb` | StatefulSet with one claim, Service | MariaDB 10.11 for the `ccnet_db`, `seafile_db` and `seahub_db` databases, `/var/lib/mysql` volume. |
| `memcached` | Deployment, Service | Memcached cache for Seahub, memory only. |

Object names are `<instance>-<component>`: instance `files` gives the Services `files-seafile`,
`files-mariadb` and `files-memcached`. The claims are
`data-files-seafile-0` and `db-files-mariadb-0`. The Seafile container reaches MariaDB and Memcached through these names, which the module builds from
the instance name, so no value repeats it. A persistent claim cannot be renamed: pick the
instance name once.

TLS ends at the gateway in front of the HTTPRoute. The pod serves plain HTTP on port 80.

## Configuration

See `#config` in `module.cue`. Required fields have no default.

| Field | Default | Effect |
|---|---|---|
| `seafileServerHostname` | required | Public hostname (`SEAFILE_SERVER_HOSTNAME`) and the host in the https URLs written to `seahub_settings.py`. |
| `adminEmail` | required | Initial admin account. Used on first boot only. |
| `secretNames.seafileEnv`, `secretNames.mariadbEnv` | `<instance>-seafile-env`, `<instance>-mariadb-env` | Names of the existing Secrets that hold the passwords (see above). |
| `storage.data.storageClass`, `storage.database.storageClass` | required | Storage class of each claim. Immutable once the claim is bound. |
| `storage.data.size`, `storage.database.size` | `100Gi`, `10Gi` | Claim size. Both claims are `ReadWriteOnce`. |
| `image`, `mariadbImage`, `memcachedImage`, `initImage` | `seafileltd/seafile-mc:11.0-latest`, `mariadb:10.11`, `memcached:1.6.18`, `busybox:1.37` | Images, each with `repository`, `tag`, `digest`, `pullPolicy`. |
| `cacheMemoryLimit` | `256` | Memcached memory in megabytes. |
| `timezone` | `Europe/Stockholm` | `TIME_ZONE` of the Seafile container. |
| `updateStrategy` | `RollingUpdate` | `RollingUpdate` or `OnDelete` for both StatefulSets. |
| `serviceType` | `ClusterIP` | Service type of the web UI. |
| `httpRoute` | unset | Gateway API HTTPRoute: `hostnames` and an optional `gatewayRef`. |
| `resources`, `mariadbResources` | unset | Requests and limits of the Seafile and MariaDB containers. |

```cue
values: {
	seafileServerHostname: "files.example.com"
	adminEmail:            "admin@example.com"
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

## Moving from version 1 of this module

Do these steps with version 2, and then move the disks to version 3.

Version 1 (`opmodel.dev/modules/seafile@v1`) took `adminPassword` and `dbRootPassword` as plain
strings and rendered the Secrets `<instance>-seafile-env` and `<instance>-mariadb-env`. Version 2
removes both fields and renders no Secret. The default Secret names are the same, but version 1 owns
those Secrets and an apply of version 2 prunes them. The pods keep running until their next
restart, which then fails. To move an instance:

1. Create two Secrets with the same keys and the current values, under names that version 1 did
   not use, for example `<instance>-seafile-credentials` and `<instance>-mariadb-credentials`.
2. Delete `adminPassword` and `dbRootPassword` from the instance values and set
   `secretNames.seafileEnv` and `secretNames.mariadbEnv` to the new names.
3. Apply. The pod templates change only in the Secret name, so with `updateStrategy: OnDelete`
   nothing restarts until you delete a pod.

The two Secrets of version 1 are in the instance inventory. An apply of version 2 prunes them
because the render no longer holds them (`--no-prune` skips this). Step 1 uses new names so that
the prune does not remove the Secrets the pods read. Not tested on a cluster. See
`DEPLOYMENT_NOTES.md`.

## Moving from the v0 module

Replace a legacy release with version 2 first, and then move the disks to version 3.

The legacy module (`opmodel.dev/modules/seafile@v0`) rendered the same workload and Service
names for a release of the same name, the claim names of version 2 of this module, and an identical pod template apart from the
selector label and the way the passwords reach the containers. Read `DEPLOYMENT_NOTES.md` before
you apply this module over a running legacy release: the selector change blocks an in-place
apply, and deleting the legacy release deletes the claims.

## Not rendered

- Any Secret. The module references `<instance>-seafile-env` and `<instance>-mariadb-env` and
  never creates them. The legacy module rendered `<release>-seafile-secret` (keys `admin-password`
  and `db-root-password`); nothing reads it here.
- Fields of the legacy `#config` with no effect: `releaseName` (derived from the instance name),
  `port`, `dbPort`, `cachePort` (fixed by the images), the `type` and `mountPath` of a storage
  entry (the claims are persistent and the paths are fixed by the images).
- A PodDisruptionBudget, pod anti-affinity, security contexts and an object-storage backend.
  Add them when a deployment needs them.
