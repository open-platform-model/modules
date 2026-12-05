# seafile — Deployment Notes

## Object names come from the instance name

Every workload, Service, claim and Secret name starts with the instance name, and the Seafile
container finds MariaDB and Memcached through those names (`DB_HOST`, the cache `LOCATION`, the
init container's wait loop). `#config` carries no second copy of the name; `components.cue`
declares the slot `#ctx: instance: name: string` because a field of the embedded `m.#Module` is
not in lexical scope in the package.

A PersistentVolumeClaim cannot be renamed and a StatefulSet selector is immutable, so the
instance name is fixed once data exists. To adopt claims that already exist, name the instance as
the old release was named and keep the component names `seafile`, `mariadb` and `memcached`.

## Passwords reach the containers through an env Secret

The catalog has no per-key secret reference for container env. Each component that needs a
password renders its own Secret, keyed by environment variable name, and mounts it with `envFrom`:

| Secret | Keys | Read by |
|---|---|---|
| `<instance>-seafile-env` | `DB_ROOT_PASSWD`, `SEAFILE_ADMIN_PASSWORD` | the `seafile` container |
| `<instance>-mariadb-env` | `MARIADB_ROOT_PASSWORD` | the `mariadb` container |

Two Secrets, not one, so MariaDB never receives the admin password. The values come from `#config`
as plain strings: keep them out of git. A rotation goes through the declaration and an apply; a
live edit of the Secret is overwritten by the next apply.

Changing a password in `#config` does not change it inside the databases:

- MariaDB reads `MARIADB_ROOT_PASSWORD` only when it creates an empty data directory. Change the
  root password in MariaDB (`ALTER USER`) before or together with the declaration, or the declared
  password and the database disagree.
- `SEAFILE_ADMIN_PASSWORD` creates the admin account on first boot only. Change an existing
  admin's password in the web UI or with Seafile's own reset script.

## Update strategy is a value

`updateStrategy` applies to both StatefulSets. `RollingUpdate` replaces the pod as soon as the pod
template changes. `OnDelete` leaves the running pod alone until you delete it, which lets an
operator choose when the web UI and the database restart. Memcached is stateless and always rolls.
There is no `Recreate`: a StatefulSet does not accept it, and the claims are `ReadWriteOnce`, so a
single replica never runs two pods on one claim.

## Storage

- `storageClass` has no default. Every claim names its class, and a bound claim's class is
  immutable. Read the class and the size off the existing claim before you set them.
- A claim never shrinks. If a claim was expanded after creation, set `size` to at least the live
  size, or the apply is refused.
- `opm instance delete` and prune keep claims by default (`--delete-data` removes them). The legacy
  line's `opm release delete` removed them. Never delete a legacy release that owns data you want.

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

For a legacy (`@v0`) release of the same name, the workload, Service, HTTPRoute and claim names
are the same and each pod template is the same apart from two things: the pod label
`module-release.opmodel.dev/name` becomes `module-instance.opmodel.dev/name`, and the passwords
move from `secretKeyRef` entries to `envFrom`.

- **Selectors.** A StatefulSet or Deployment selector cannot change. The legacy workloads select
  on the old label, so an in-place apply is refused. Delete each workload with
  `--cascade=orphan` (never a claim, never a pod), put the new label on the running pods and on
  the memcached ReplicaSet, then apply; the new workloads adopt the pods. Check that every
  rendered workload name equals a live one first: a renamed workload starts a second pod on the
  same `ReadWriteOnce` claim.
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
