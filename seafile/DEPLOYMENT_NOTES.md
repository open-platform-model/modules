# seafile — Deployment Notes

## Upgrade from 2.x to 3.0.0 (catalog 5)

Version 3.0.0 uses catalog 5. The two claims of the module get new names. You must move both disks,
or Seafile cannot keep its files and MariaDB cannot keep its databases.

Follow [Move to catalog 5](https://open-platform-model.github.io/opmodel.dev/v1.5/docs/authoring/move-to-catalog-5/).

### Before the upgrade

1. Use the `opm` CLI 1.5.0 or newer, and the controller 1.5.0 or newer where you use it.
2. Where you have a Platform, make it serve catalog 5 (`opmodel.dev/catalogs/opm@v5` 5.0.0) and
   keep catalog 4. The page tells you how.
3. Make a backup of both disks: the files and a database dump.

### Names for this module

| StatefulSet (`STS`) | Volume (`VOL`) | Claim before (`OLD`) | Claim after (`NEW`) |
| --- | --- | --- | --- |
| `<instance>-seafile` | `data` | `<instance>-seafile-data` | `data-<instance>-seafile-0` |
| `<instance>-mariadb` | `db` | `<instance>-mariadb-db` | `db-<instance>-mariadb-0` |

Move both in one window, before you apply the new version. Do the steps of the page for each
StatefulSet: delete both StatefulSets, then move both claims. `memcached` has no disk.

A StatefulSet name of more than 54 characters needs one more step. The page tells you which.

### The module path changes

The path is `opmodel.dev/modules/seafile@v3`. Change it at the step of the page that applies the
new version. Your values do not change.

- `ModuleInstance` of the controller:

  ```yaml
  spec:
    module:
      path: opmodel.dev/modules/seafile@v3
      version: v3.0.0
  ```

- Instance package of the CLI: change the major in the import of the module to `@v3`. Then run, in
  the folder of the package:

  ```bash
  export CUE_REGISTRY='opmodel.dev=ghcr.io/open-platform-model,registry.cue.works'
  cue mod get opmodel.dev/modules/seafile@v3.0.0
  cue mod tidy
  ```

## Object names come from the instance name

Every workload, Service and claim name, and each default Secret name, starts with the instance
name. The Seafile container finds MariaDB and Memcached through those names (`DB_HOST`, the cache
`LOCATION`, the init container's wait loop). `#config` carries no second copy of the name; `components.cue`
declares the slot `#ctx: instance: name: string` because a field of the embedded `m.#Module` is
not in lexical scope in the package.

A PersistentVolumeClaim cannot be renamed and a StatefulSet selector is immutable, so the
instance name is fixed once data exists. To adopt the data of an old release, name the instance as
the old release was named and keep the component names `seafile`, `mariadb` and `memcached`.

## Passwords come from Secrets that exist before the apply

The module renders no Secret and `#config` holds no password. The values of an instance are
stored in the cluster, so a password there would be stored there too. Each container reads its
password from a Secret that someone else created, by name, with `envFrom`. A pod does not start
while its Secret is missing, so create both Secrets in the instance namespace before the first
apply.

| Slot | Default name | Keys | Read by |
|---|---|---|---|
| `secretNames.seafileEnv` | `<instance>-seafile-env` | `DB_ROOT_PASSWD`, `SEAFILE_ADMIN_PASSWORD` | the `seafile` container |
| `secretNames.mariadbEnv` | `<instance>-mariadb-env` | `MARIADB_ROOT_PASSWORD` | the `mariadb` container |

- `DB_ROOT_PASSWD` and `MARIADB_ROOT_PASSWORD` are the same MariaDB root password. Two Secrets,
  so MariaDB never receives the admin password.
- Extra keys in a Secret end up in the container environment too, because of `envFrom`. Keep the
  Secrets to the keys in the table.
- A change to a Secret reaches a container only when its pod restarts. With `OnDelete`, delete
  the pod.
- The module cannot check a Secret. A missing Secret shows as a pod stuck in
  `CreateContainerConfigError`. A missing key does not stop the pod, because `envFrom` takes
  whatever keys exist: the variable is absent and Seafile or MariaDB fails later at start. A wrong
  value shows as a database login failure.

Changing a password in the Secret does not change it inside the databases:

- MariaDB reads `MARIADB_ROOT_PASSWORD` only when it creates an empty data directory. Change the
  root password in MariaDB (`ALTER USER`) first, then change both Secrets and restart both pods.
  Seafile's own configuration on the `/shared` claim may also hold the database login: check it
  before a rotation.
- `SEAFILE_ADMIN_PASSWORD` creates the admin account on first boot only. Change an existing
  admin's password in the web UI or with Seafile's own reset script.

### Moving from version 1 of this module

Version 1 rendered both Secrets from `adminPassword` and `dbRootPassword`, under the default names
above. Those two Secrets are in the instance inventory. An apply of version 2 prunes them because
the render no longer holds them, unless the apply passes `--no-prune`. Do not let the prune
remove the Secrets the pods read:

1. Create two new Secrets with the keys above and the current values, under other names.
2. Set `secretNames.seafileEnv` and `secretNames.mariadbEnv` to them and delete the two password
   values from the instance.
3. Apply. Only the Secret name in the two pod templates changes. Use `updateStrategy: OnDelete`
   to restart at a time you choose.

If the prune removes them anyway, the default pod templates do not change, so nothing rolls and the
running pods keep their environment. The next restart (drain, OOM, a deleted pod under `OnDelete`)
then fails with `CreateContainerConfigError` until the Secrets exist again.

Not tested on a cluster. Creating the old names yourself before the apply does not help, because
the prune removes by name.

## Update strategy is a value

`updateStrategy` applies to both StatefulSets. `RollingUpdate` replaces the pod as soon as the pod
template changes. `OnDelete` leaves the running pod alone until you delete it, which lets an
operator choose when the web UI and the database restart. Memcached is stateless and always rolls.
There is no `Recreate`: a StatefulSet does not accept it, and the claims are `ReadWriteOnce`, so a
single replica never runs two pods on one claim.

## Storage

- `storageClass` has no default. Every claim names its class, and a bound claim's class is
  immutable. Read the class and the size off the existing claim before you set them.
- A claim never shrinks. Kubernetes does not change a claim template, so a new `size` or
  `storageClass` is refused on a running instance. See "Change a disk later" on the page above.
- `opm instance delete` and prune keep the claims, with `--delete-data` too. Remove them with
  `kubectl`. The legacy line's `opm release delete` removed them. Never delete a legacy release that owns data you want.

## TLS and the settings file (carried over from the legacy module)

The pod serves plain HTTP; the gateway ends TLS. Two behaviours of the image break Seahub behind
a gateway, and the module fixes both:

1. The image's bootstrap script derives `SERVICE_URL` and `FILE_SERVER_ROOT` from the scheme and
   writes them on first boot only. Seahub runs Django 4.2, which rejects the https login POST with
   a CSRF 403 unless the request scheme and `CSRF_TRUSTED_ORIGINS` agree.
2. The image hardcodes the cache host `memcached:11211`, which does not resolve here.

`FORCE_HTTPS_IN_CONF=true` keeps first-boot URLs on https. The `seahub-config` init container then
appends an `# OPM-MANAGED-OVERRIDES` block to `seafile/conf/seahub_settings.py` on the `/shared`
claim: https `SERVICE_URL` and `FILE_SERVER_ROOT`, `CSRF_TRUSTED_ORIGINS`,
`SECURE_PROXY_SSL_HEADER`, and a `CACHES` entry that points at `<instance>-memcached:11211`.

- The init container writes the block once. If the marker is already in the file it changes
  nothing, so a changed hostname or instance name is not rewritten: edit the file by hand.
- On a fresh install the settings file does not exist when the init container runs, so the block
  lands on the first pod restart.

## First boot is slow

Seafile creates three databases and runs Django migrations on first start. Readiness allows about
ten minutes (40 failures at 15 s) and liveness starts after five. A `wait-for-mariadb` init
container blocks the Seafile pod until MariaDB accepts connections on 3306.

## Replacing a legacy-line release

Do these steps with version 2 of the module, and then move the disks to version 3 as above.

For a legacy (`@v0`) release of the same name, the workload, Service, HTTPRoute and claim names
are the same as in version 2 and each pod template is the same apart from two things: the pod label
`module-release.opmodel.dev/name` becomes `module-instance.opmodel.dev/name`, and the passwords
move from `secretKeyRef` entries to `envFrom`.

- **Selectors.** A StatefulSet or Deployment selector cannot change. The legacy workloads select
  on the old label, so an in-place apply is refused. Delete each workload with
  `--cascade=orphan` (never a claim, never a pod), put the new label on the running pods and on
  the memcached ReplicaSet, then apply; the new workloads adopt the pods. Check that every
  rendered workload name equals a live one first: a renamed workload starts a second pod on the
  same `ReadWriteOnce` claim.
- **Secrets.** The new Secrets do not exist yet. Create `<instance>-seafile-env` and
  `<instance>-mariadb-env` (or the names in `secretNames`) before the first apply, with the
  values of the legacy Secret: `db-root-password` is `DB_ROOT_PASSWD` and
  `MARIADB_ROOT_PASSWORD`, `admin-password` is `SEAFILE_ADMIN_PASSWORD`.
- **Pod roll.** The template changed (env source and label), so a pod restarts the next time it
  is replaced. With `updateStrategy: OnDelete` the restart happens when you delete the pod.
- **Orphan Secret.** The legacy `<release>-seafile-secret` stays in the cluster, unmanaged,
  with the old passwords. Delete it once nothing reads it.
- **Do not delete the legacy release.** It deletes the claims. A reclaim policy of `Retain` keeps
  the volume but not the claim binding.
- **Image tag.** `11.0-latest` moves. A pod restarted on a node without the cached image can pull
  a newer build than the one that is running. Pin the running image's digest before the first
  apply, so the adopted template already matches the running image. With `OnDelete` either order
  rolls nothing until a pod is deleted, but one instruction is easier to follow.
- **Fixed fields.** `port`, `dbPort`, `cachePort` and the storage `type` and `mountPath` are no
  longer values; see the README.
