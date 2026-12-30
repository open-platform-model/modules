## Context

One new directory, `zot/`, and the two release-please files. Patterns in use from `DESIGN_PATTERNS.md`:
"Secrets by reference" (1), ConfigMap rendering (5), hoisted guards (6), `debugValues` (11), trait
composition (12) and module identity (13). The shape is the one of the `rustfs` module.

## Goals / Non-Goals

**Goals:** nobody writes without a password; a new pod, an update and a deleted instance lose no data; the
pod runs under the Pod Security level `restricted`.

**Non-Goals:** rights for each user or repository, several servers, mirrors, S3, the page, a backup, routes.

## Decisions

### The minimal build

zot has a build with a page, search and a scanner, and a minimal one. A registry needs only the second. It
is smaller, starts in a second and took 27 MiB of memory.

### Users as a file

One `secretRef` volume with `items` for `htpasswd`. A missing Secret or key then stops the pod with an event
that names it. zot reads the file again when it changes, so a new password needs no new pod.

```cue
volumes: users: secretRef: {
	name: _usersSecretName // "<instance>-zot-users", or secretNames.users
	items: [{key: "htpasswd", path: "htpasswd"}]
	defaultMode: 0o440
}
```

An empty file, or a password that is no bcrypt hash, lets nobody in: zot starts and refuses every login.
That is closed and not open, so the module does not check it, and the README says what it looks like.

### Rights

zot gives rights by lists of user names. The module gives the same rights to everybody in the Secret, by
`defaultPolicy`, so no name has to stand in the values too. `anonymousPolicy` is left out unless
`anonymousRead` is set, and it never holds more than `read`.

```cue
accessControl: repositories: "**": {
	defaultPolicy: ["read", "create", "update", if #config.allowDelete {"delete"}]
	if #config.anonymousRead {anonymousPolicy: ["read"]}
}
```

`allowDelete` is off by default, because a script with a password should not be able to remove what others
fetch. A registry that must make room needs it.

### One copy

`scaling: count: 1`, and no field for more. Two programs on one folder destroy it.

### No routes

The catalog renders an HTTPRoute that names no listener, and without one the registry answers on plain HTTP
too, where the password would travel in clear. The README shows the route in full instead. A field for it can
be added later without a break.

### Names

Component `zot` and volume `data` give the claim `data-<instance>-zot-0`. Kubernetes never changes a claim
template, so both names are fixed for good.

## Research & Decisions

### Users
**Context**: what zot v2.1.24 does with a faulty list.
**Explored**: the image with a good file, an empty one, none, and one with a password that is no hash; a user added while it ran.
**Decision**: a file with `items`.
**Rationale**: without the file it stopped and named it. With the empty one and the plain password it started and refused every login. The added user could log in after seconds.

### Rights
**Context**: whether reading can be open while writing is not.
**Explored**: a push, a fetch and a delete with and without a password.
**Decision**: `anonymousPolicy` with `read` only.
**Rationale**: reading worked without a password, and pushing and deleting were refused.

### The pod
**Context**: whether the image runs under `restricted`, and how it can be asked for its health.
**Explored**: another user than root, read-only root, no capabilities, a stop; `/livez`, `/readyz`, `/startupz`.
**Decision**: all of it is set, with `/readyz` and `/livez` for the probes.
**Rationale**: it ran and stopped within half a second with exit code 0. The three answer 200 without a login.

## Risks / Trade-offs

- [Somebody opens the registry on plain HTTP and sends the password in clear] -> the README's route names the listener with TLS.
- [A full disk stops publishing, and nothing can be deleted] -> `allowDelete`, and `DEPLOYMENT_NOTES.md` says how to grow the disk.

## Durable decisions

- The names and the path that never change, how to grow the disk and to change a password: `zot/DEPLOYMENT_NOTES.md`.
