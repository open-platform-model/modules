## Context

One new directory, `rustfs/`, and the two release-please files. Patterns in use from
`DESIGN_PATTERNS.md`: hoisted guards (6), `debugValues` (11), trait composition (12), module identity
(13) and "Secrets by reference" (1).

The image runs as user and group 10001. It speaks S3 on port 9000 and serves its page on 9001. The
page needs only its own port: it sends its S3 and admin requests there too.

## Goals / Non-Goals

**Goals:** the store never falls back to the login from the factory; a new pod, an update and a
deleted instance lose no data; the pod runs under the Pod Security level `restricted`.

**Non-Goals:** more than one server or disk, buckets and keys as values, a backup, routes.

## Decisions

### Login as files

One `secretRef` volume with `items` for `access-key` and `secret-key`, read by RustFS through
`RUSTFS_ACCESS_KEY_FILE` and `RUSTFS_SECRET_KEY_FILE`. A missing Secret or key then stops the pod with an
event that names it. This departs from "Secrets by reference", which uses `envFrom`: there a missing
key does not stop the pod, and RustFS starts with `rustfsadmin` as name and password. An empty key
passes the mount, and the image itself refuses it.

```cue
volumes: admin: secretRef: {
	name: _adminSecretName // "<instance>-rustfs-admin", or secretNames.admin
	items: [{key: "access-key", path: "access-key"}, {key: "secret-key", path: "secret-key"}]
	defaultMode: 0o440
}
```

RustFS only warns when the Secret holds `rustfsadmin`. So a line of shell looks at the secret key, stops the
pod when it is that one, and hands over to the script of the image with `exec`.

### One copy

`scaling: count: 1`, and no field for more. Two pods on one disk destroy it, and several servers need
another layout of the disks. A StatefulSet stops the old pod before it starts the new one.

### The path of the data

The volume is always at `/data`, and there is no field for it. RustFS writes the path into its data
and refuses to start when the same data are at another one.

```cue
container: volumeMounts: data: _volumes.data & {mountPath: "/data"}
```

### The disk

`storage.data.size` and `storage.data.storageClass` are required and have no default. RustFS warns against NFS
and recommends XFS, and the module cannot see what stands behind a class. A default would hide that
choice.

### No routes

The page and the store need a name each. The catalog renders one HTTPRoute for each component, and the
second would need a component that has no workload. The README shows both routes in full instead.
A field for them can be added later without a break.

### No call to the internet

`RUSTFS_CHECK_UPDATE` is `false`, and there is no field for it. The version comes from the module, so a
notice about a newer one leads nowhere.

### Logs and temporary files

Logs go to the output of the container. `/tmp` is an `emptyDir`. The root is read-only.

### Probes and rights

The readiness probe asks `/health/ready`. The liveness probe looks at the port only, because a restart
mends no disk. The pod gets no Kubernetes token.

### Stopping

RustFS ends running requests for 10 seconds and then cuts them, and no setting changes that. The 30 seconds
of Kubernetes are enough, so the module sets no other time.

### Names

Component `rustfs` and volume `data` give the claim `data-<instance>-rustfs-0`. Kubernetes never changes a
claim template, so both names are fixed for good.

## Research & Decisions

### Login
**Context**: what RustFS 1.1.0 does without a login.
**Explored**: the image with no login, with an empty file, with a file that is not there, and with a line break at the end of the file.
**Decision**: files with `items`.
**Rationale**: with no login it started and took `rustfsadmin`. With the empty and the missing file it stopped and named the variable. The line break does no harm.

### Rights
**Context**: whether the image runs under `restricted`.
**Explored**: user 10001, read-only root, no capabilities, logs to the output.
**Decision**: all of it is set.
**Rationale**: it was ready after one second, and stopped within half a second with exit code 0.

### Calls to the internet
**Context**: whether RustFS talks to anybody by itself.
**Explored**: all packets to port 443 in the first 45 seconds, with the setting on and off.
**Decision**: off.
**Rationale**: by default it asked `version.rustfs.com`. With `RUSTFS_CHECK_UPDATE=false` nothing left the container.

### The way through a gateway
**Context**: S3 clients sign the host name, and a backup sends large files.
**Explored**: the module on a cluster behind an Istio gateway with TLS: restic with a file of 3 GiB, two backups, prune, a full check and a restore; the page in a browser; the listener without TLS.
**Decision**: two plain routes in the README, with `sectionName`.
**Rationale**: all of it worked, and plain HTTP reached neither the store nor the page.

### Another path
**Context**: whether a copy of the disk can be opened somewhere else.
**Explored**: a snapshot from the middle of a write, opened at another path and at the same one.
**Decision**: the path is fixed.
**Rationale**: at another path RustFS did not start. At the same one every finished backup was there.

## Risks / Trade-offs

- [The storage class makes an NFS volume] -> the README says so before the first step.
- [Kubernetes sets the group of every file at each start of the pod, which takes long with millions of objects] -> `DEPLOYMENT_NOTES.md` says so, and that the class can avoid it.
- [The start script relies on `/etc/rustfs/entrypoint.sh` of the image] -> `#config.image` says so.
- [A newer image changes the data, and the older one cannot read them] -> `DEPLOYMENT_NOTES.md` says to save the disk first.

## Durable decisions

- The names and the path that never change: `rustfs/DEPLOYMENT_NOTES.md`.
- How to grow the disk, to update, and to read the data without a cluster: `rustfs/DEPLOYMENT_NOTES.md`.
- What the disk needs: `rustfs/DEPLOYMENT_NOTES.md`.
