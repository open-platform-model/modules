## Context

`seafile/module.cue`, `seafile/components.cue`, `seafile/README.md`, `seafile/DEPLOYMENT_NOTES.md`,
`seafile/cue.mod/module.cue`, `seafile/identity/identity.cue` and `DESIGN_PATTERNS.md`. Version 1
rendered a Secret per password-bearing component from two plain-string fields. The containers
already read them by `envFrom`, so only the Secret object and its source fields go away. Patterns
in play: optional field guards (section 6) and the sensitive-field rule (section 1), which this
change amends.

## Goals / Non-Goals

**Goals:**
- No secret value in `#config`, `debugValues` or any rendered object.
- Pod templates of version 1 stay equal for the default names.

**Non-Goals:**
- Creating the Secrets. The operator does that with a tool of choice.
- A per-key `secretKeyRef`. `envFrom` stays, so the pod templates do not change.
- Checking the Secrets' content from the module. CUE cannot read the cluster.

## Decisions

- One optional struct `secretNames` with one optional slot per Secret and no default in
  `#config`. A default in `#config` would be a second copy of the instance name. The component
  computes it from `#ctx.instance.name`, as version 1 did for the rendered name.
- Slot names are the Secret roles, `seafileEnv` and `mariadbEnv`, not the container names, so a
  later extra Secret has a place.
- A name is checked against the DNS-1123 subdomain rule in `#config` (pattern plus at most 253
  characters), so a bad override fails at build and not at apply.
- Two Secrets stay, so the MariaDB container never receives the admin password.
- Path major v2: see the proposal. `Version` is `2.0.0` in the same commit because the version
  major must equal the path major for every gate.

## Research & Decisions

### Rendered comparison with version 1
**Context**: the change must not alter any object except the two Secrets.
**Explored**: version 1 and this tree, rendered with the same values, compared object by object
after a YAML parse. Also a render with both overrides, one override, and the default names.
**Decision**: 11 objects become 9. Every remaining object is equal except two labels that follow
the module path and version (`module.opmodel.dev/uuid`, `module.opmodel.dev/version`). The pod
templates are equal. An override changes only the `envFrom` Secret name of its container.
**Rationale**: the claims and Services keep their names, so no running instance is replaced.

## Risks / Trade-offs

- A missing Secret stops the pod at start -> the README and `DEPLOYMENT_NOTES.md` say the Secrets
  must exist before the apply.
- An apply of version 2 over an instance applied with version 1 prunes the two Secrets ->
  `DEPLOYMENT_NOTES.md` gives a migration that uses new names. Not tested on a cluster.
- `envFrom` takes every key of the Secret -> the notes list the keys and say to keep to them.

## Durable decisions

- Secrets by reference, with the slot, default name and conditional shape, lands in
  `DESIGN_PATTERNS.md` (done in section 1 of this change).
- The Secret table, rotation order and the move from version 1 land in
  `seafile/DEPLOYMENT_NOTES.md` (done in section 1).
