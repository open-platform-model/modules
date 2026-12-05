## Why

Seafile needs two StatefulSets (the server and its MariaDB), a Memcached Deployment, two
persistent claims and an optional HTTPRoute. The v2 line has no module for it, and the existing
`web_app` module runs one stateless container, so it cannot host it. The legacy v0 train carries
a `seafile` module; operators moving off that train need a v2-line module that renders the same
workload, Service and claim names, so a running release can move without losing its data.

## What Changes

**New module directory `seafile/` (release class `feat:`):** a port of the v0 module to core v2
and catalog v4.

- `seafile` component: StatefulSet, Service, `/shared` claim, optional HTTPRoute, and an env
  Secret for the admin and database passwords. Two init containers: one waits for MariaDB, one
  patches `seahub_settings.py` for a TLS-terminating gateway, as in v0.
- `mariadb` component: StatefulSet, Service, `/var/lib/mysql` claim, env Secret.
- `memcached` component: Deployment and Service.
- Registered in `release-please-config.json` and `.release-please-manifest.json` at `1.0.0`.

Path major: the module publishes as `opmodel.dev/modules/seafile@v1`. The legacy train publishes
this path at `v0` and the `v1` train never published it, so the cross-train major separation rule
holds.

**Not carried over, changed:**
- `releaseName` is gone. The Service hostnames derive from the instance name.
- `port`, `dbPort` and `cachePort` are gone. The images fix them, and the v0 `cachePort` changed
  the container port without changing the port Memcached listens on.
- The `type` and `mountPath` of a storage entry are gone. The data directories are fixed by the
  images, and Seafile on `emptyDir` loses its data on every restart.
- `storage.*.storageClass` is required (the catalog requires a class on every claim).
- `seafileServerHostname` and `adminEmail` have no default (v0 defaulted to `example.com`
  values that produce broken links).
- `adminPassword` and `dbRootPassword` are plain strings, not `{value: ...}` structs, and arrive
  through `envFrom` Secrets named `<instance>-seafile-env` and `<instance>-mariadb-env`. v0
  rendered one Secret `<release>-seafile-secret`; it is not rendered here.
- New value `updateStrategy` (`RollingUpdate` or `OnDelete`) for both StatefulSets.

## Before / After

**Before**

none

**After**

```cue
// seafile/module.cue
#config: {
	image:          res.#Image & {repository: *"seafileltd/seafile-mc", tag: *"11.0-latest", ...}
	mariadbImage:   res.#Image & {repository: *"mariadb", tag: *"10.11", ...}
	memcachedImage: res.#Image & {repository: *"memcached", tag: *"1.6.18", ...}
	initImage:      res.#Image & {repository: *"busybox", tag: *"1.37", ...}
	cacheMemoryLimit: int & >=64 | *256
	timezone:         string | *"Europe/Stockholm"

	seafileServerHostname!: string & !=""
	adminEmail!:            string & !=""
	adminPassword!:         string & !=""
	dbRootPassword!:        string & !=""

	storage: {
		data: {size: string | *"100Gi", storageClass!: string & !=""}
		database: {size: string | *"10Gi", storageClass!: string & !=""}
	}
	updateStrategy: "RollingUpdate" | "OnDelete" | *"RollingUpdate"
	serviceType:    "ClusterIP" | "NodePort" | "LoadBalancer" | *"ClusterIP"
	httpRoute?: {hostnames: [...string], gatewayRef?: {name: string, namespace?: string}}
	resources?:        res.#ResourceRequirementsSchema
	mariadbResources?: res.#ResourceRequirementsSchema
}

// seafile/components.cue
#components: {
	seafile:   {bp.#StatefulWorkload, res.#Secrets, tr.#Expose, tr.#HttpRoute, ...}
	mariadb:   {bp.#StatefulWorkload, res.#Secrets, tr.#Expose, ...}
	memcached: {bp.#StatelessWorkload, tr.#Expose, ...}
}
```

Rendered objects for an instance `seafile`: Services `seafile-seafile`, `seafile-mariadb`,
`seafile-memcached`; StatefulSets `seafile-seafile` and `seafile-mariadb`; Deployment
`seafile-memcached`; claims `seafile-seafile-data` and `seafile-mariadb-db`; Secrets
`seafile-seafile-env` and `seafile-mariadb-env`; HTTPRoute `seafile-seafile` when `httpRoute` is
set. Against a render of the v0 module for the same values, the names, claim specs, Service
ports, HTTPRoute and every pod template field are equal except the selector label and the
password env source.

## Catalog contract

Requires `opmodel.dev/core@v2` v2.0.0-beta.4 and `opmodel.dev/catalogs/opm@v4` v4.6.0, the pins
every module on `main` carries today. No `task deps:update` is needed first. The module uses
catalog blueprints and traits only (`#StatefulWorkload`, `#StatelessWorkload`, `#Expose`,
`#HttpRoute`, `#Secrets`); no `k8s-*` passthrough and no `#Objects`. The catalog has no per-key
secret reference for container env, so the passwords use `envFrom` on a rendered Secret.

## Impact

- `seafile/`: new, `feat:`. No path major moves.
- An instance named as a legacy release keeps the legacy claim names. Any other instance name
  creates new, empty claims.
- The workload selectors change label (`module-release.opmodel.dev/name` to
  `module-instance.opmodel.dev/name`). A selector is immutable, so an in-place apply over a legacy
  release is refused; the workloads are orphan-deleted and re-adopted. See
  `seafile/DEPLOYMENT_NOTES.md`.
- Deleting the legacy release deletes the claims and the data on them under a `Delete` reclaim
  policy, and the volumes of a `Retain` class lose their binding. Do not delete it.
- The legacy `<release>-seafile-secret` stays behind unmanaged after a handover.
- An operator moving from the v0 module rewrites its values: the two passwords become plain
  strings, the removed fields are deleted, and `storageClass` stays required.

## Enhancement

None.
