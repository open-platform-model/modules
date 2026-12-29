## Context

One new directory, `forgejo/`, and the two release-please files. Patterns in use from
`DESIGN_PATTERNS.md`: hoisted guards (6), `debugValues` (11), trait composition (12), module
identity (13) and "Secrets by reference" (1).

The image is Forgejo's own without root rights. At each start its entrypoint copies the environment
into the config file: `FORGEJO__<section>__<KEY>` sets a value, and `FORGEJO__<section>__<KEY>__FILE`
reads it from a file.

## Goals / Non-Goals

**Goals:** a restart, an update and a restore lose nothing; no secret value outside the Secret and the
memory of the pod; the pod runs under the Pod Security level `restricted`.

**Non-Goals:** more than one copy, a database outside the pod, a backup.

## Decisions

### Order of the pod

```text
init: before-start   beforeStart.script, only when set. sh -e, working folder /var/lib/gitea, no Secret
init: setup          link to the config file, `forgejo migrate`, the first account
main: forgejo        ports 3000 (web) and 2222 (SSH, when set)
```

- The database is changed in `setup` and not by the server, so no probe can stop it halfway.
- `before-start` MUST run before `setup`: a script that puts an exported database in place would
  otherwise replace the one that was just changed.
- The script runs at every start, so it has to look for its own reason to act. When it fails, the
  pod does not go on.
- A script and not a whole container of the End-user: moving files needs only a shell, and the
  schema stays small.

### Secret as files

`secretRef` volumes with `items`, one for the keys and one for `ADMIN_PASSWORD`. Only `setup`
mounts them. A missing key then stops the pod with an event that names it. This departs
from "Secrets by reference", which uses `envFrom`: there a missing key does not stop the pod, and
Forgejo starts with an empty `SECRET_KEY` without a word. A key that is there and empty passes the mount,
so `setup` refuses it, and an `ADMIN_PASSWORD` of fewer than 8 characters too. The field is `secretName` and not a map of
slots, because there is one Secret.

Forgejo takes `JWT_SECRET` and `LFS_JWT_SECRET` only as 32 bytes in base64url without padding. In place of another
one it makes its own at each start, and reports nothing. So `setup` checks their form.

`setup` copies each key that it has checked to `/etc/forgejo`, and Forgejo reads the copies. Its container does not
mount the Secret: when only that container restarts, `setup` does not run, and a Secret that changed meanwhile would
get past every check.

### Config file in memory

`/etc/forgejo` is an `emptyDir` in memory and holds `app.ini`. `setup` makes the link
`/var/lib/gitea/custom/conf/app.ini` to it.

- The volume, and so each copy of it, holds no key.
- Forgejo writes the path of its config file into the hooks of every repository. With the link this
  is the usual path of the image, so a volume also fits another installation of the same image.
- A real file at that path comes from another installation and may hold the only copy of its keys.
  `setup` MUST stop there, and say so, instead of replacing it.
- The rest of `custom/` stays on the volume, so files that an End-user puts there are used.

Forgejo's own way is to write two more private keys to the volume, also with OAuth2 and Actions unused.
Two defaults in `settings` prevent it:

- `oauth2.JWT_SIGNING_ALGORITHM` is `HS256`, which signs with `JWT_SECRET`. With `RS256`, who holds a copy of
  the volume can sign a token for an account that uses such a login. Some programs accept only `RS256`,
  so the End-user can set it.
- `actions.ID_TOKEN_SIGNING_PRIVATE_KEY_FILE` lies in memory. The key is new at each start of the pod, and a
  service that checks such a token fetches the public half again.

Two kinds of keys have no such setting, and Forgejo keeps them in the database: one for each owner who uses the
registry for Debian, RPM, Alpine or Arch (`packages.ENABLED`), and one for each account that speaks to other forges
(`federation.ENABLED`). Both settings are off by default. By its source, Forgejo 15.0.15 stores one more private key in
clear, for a certificate that it gets itself (`server.PROTOCOL: "https"` with ACME). That does not work with this module:
its probes and its route speak HTTP. The README names the other three settings.

### SSH key of the server

With `ssh`, the key by which a client recognizes the forge is `SSH_HOST_KEY` in the Secret, and
`server.SSH_SERVER_HOST_KEYS` names a copy of it in memory. Forgejo's own way is to make one on the volume,
where each copy of the volume would hold it. With a file that it cannot read, Forgejo starts, makes one that
lasts until the next start, and reports nothing. So `setup` makes the copy with `ssh-keygen`, in the form of
OpenSSH, and stops when that fails, because `ssh-keygen` reads more forms than Forgejo.
`setup` prints the public half and its fingerprint, for somebody who connects for the first time.

### First account

With `admin`, `setup` makes one account with admin rights when the database holds no account at all,
and Forgejo asks for a new password at the first login. It never touches an account afterwards.

### Settings

`settings` is an open map with Forgejo's names, rendered as environment variables. `.` and `-` in a
section are written `_0X2E_` and `_0X2D_`. The defaults of the module stand inside the map, so each
can be changed like any other setting. What the module sets itself is refused with `error()` and a
text that names what to use, because the plain conflict of CUE does not say what to do.

- The refusals hold in capital and small letters, and a section with a capital letter is refused as a
  whole: the image writes each section in small letters, so `Security` would set `security`.
- `SSH_PORT` gets its default from `ssh.port` in the component. A default in `#config` that depends on the
  optional `ssh` reaches the render without a value.
- `$` is doubled in every text of the End-user, because Kubernetes turns `$$` into `$`, and `$(NAME)` into
  a variable, in arguments and in the environment.

### Probes and rights

The readiness probe asks `/api/healthz`, which also fails with the database or the cache. A restart mends
neither, so the liveness probe looks at the port only. The pod gets no Kubernetes token, because
Forgejo never talks to Kubernetes.

### Route

The rule asks for no time limit (`timeouts.request: "0s"`). Gateways have limits of their own, and Envoy Gateway
ends a request after 15 seconds, which breaks each larger clone, push and download.

### Image

The digest is a default only together with the default tag. Otherwise another `tag` would show in the pod while
the digest still brings the old Forgejo.

### Names

Component `forgejo` and volume `data` give the claim `data-<instance>-forgejo-0`. Kubernetes never
changes a claim template, so both names, and the path of the config file, are fixed for good.

### Left out against the neighbours

`serviceType`, `port`, `timezone` and `logLevel`: nothing asks for the first two, and `settings`
covers the others.

## Research & Decisions

### Keys and the config file
**Context**: where the keys may be.
**Explored**: the image with a read-only root and the config file in memory; a start with no key.
**Decision**: files from the Secret, config in memory.
**Rationale**: none of the keys was on the volume. Without `SECRET_KEY` Forgejo started with an empty one and logged nothing.

### Empty values
**Context**: what Forgejo does with a value that is there and empty.
**Explored**: `setup` against the image, with an empty `ADMIN_PASSWORD` and an empty `SECRET_KEY`.
**Decision**: `setup` stops and names the key.
**Rationale**: Forgejo made an account with admin rights and an empty password, and logged nothing.

### Time limit of the route
**Context**: a clone of 400 MB over a line of 60 Mbit/s, through Envoy Gateway.
**Explored**: the route without a time limit of its own, and with `timeouts.request: "0s"`.
**Decision**: `0s`.
**Rationale**: without it the clone ended with HTTP 504 after 18 seconds. With it, it went through in 77.

### Update
**Context**: whether `forgejo migrate` alone is enough.
**Explored**: a volume of 13.0.0, changed by `forgejo migrate` of 15.0.15 before the server started.
**Decision**: the change runs in `setup`.
**Rationale**: account and repository were there, and the log names each step.

## Risks / Trade-offs

- [A misspelled setting does nothing, and neither OPM nor Forgejo says so] -> the README says how to look at the config in use.
- [`SECRET_KEY` is lost] -> second factors have to be set up again. The README says to keep the Secret apart from the volume, and that a restore needs both.
- [The first account that signs up on an empty forge gets admin rights, whoever it is. Forgejo does that itself] -> the README says to make an account before sign-up is opened.
- [A change of the database that is killed can leave a database that no Forgejo reads] -> nothing in the pod has a time limit before the server, and the notes name what else cuts it off: a forced deletion, a limit of memory that is too small, a node that goes down.
- [`/metrics` switched on without a token is readable by everybody who reaches the page] -> the README says so.
- [A newer image changes the database, and the older one cannot read it] -> `DEPLOYMENT_NOTES.md` says to save the volume first.

## Durable decisions

- The names that never change, the order of the pod, and why the config file is in memory: `forgejo/DEPLOYMENT_NOTES.md`.
- What to save, how to copy the database while it runs, and how to put it back: `forgejo/DEPLOYMENT_NOTES.md`.
- How to grow the volume: `forgejo/DEPLOYMENT_NOTES.md`.
- Secrets as files, and no default in `#config` that depends on an optional field: `DESIGN_PATTERNS.md`, sections 1 and 6.
