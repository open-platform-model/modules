## Context

New directory `seafile/` (`cue.mod/module.cue`, `identity/identity.cue`, `module.cue`,
`components.cue`, `README.md`, `DEPLOYMENT_NOTES.md`) plus the two release-please files. The
module follows `gotify/`: a stateful blueprint with the expose and HTTP route traits, hoisted
conditionals at component level (the closedness pitfall), and plain-string secrets. It adds a
second StatefulSet, a stateless workload and per-component Secrets. It deviates from no pattern
in `DESIGN_PATTERNS.md`, except that it drops the `#storageVolume` type switch (see Decisions).

## Goals / Non-Goals

**Goals:**
- A render that equals the v0 module's render for the same values: same object names, claim specs,
  Service ports, HTTPRoute and pod templates, apart from the selector label and the password env
  source. A running legacy release then moves without a data copy.
- Expose the StatefulSet update strategy as a value, so an operator can move a running release
  without a restart and roll later.

**Non-Goals:**
- Security contexts, a PodDisruptionBudget, anti-affinity, an external object store. v0 rendered
  none of them and no consumer asks (Principle V).
- A per-key secret reference. The catalog has none; this module uses `envFrom`.

## Decisions

- Component names `seafile`, `mariadb` and `memcached` stay as in v0. Object names are
  `<instance>-<component>`, so the names match the legacy ones only under these component names.
- The instance name builds `DB_HOST`, the wait loop, the cache `LOCATION` and the Secret names,
  through a re-declared `#ctx: instance: name: string` slot. `releaseName` is removed.
- Each password-bearing component gets its own env Secret, so MariaDB never receives the admin
  password through `envFrom`.
- `storage.*.storageClass` is required and `#storageVolume` is dropped: the catalog requires a
  class and an access mode on every claim, the v0 `emptyDir` and `nfs` types had no valid use for
  Seafile's data or a MariaDB data directory, and `mountPath` is fixed by the images
  (Principle V).
- Memcached carries `RollingUpdate` because the stateless blueprint requires a concrete
  strategy; v0 rendered none, which is the same API default.
- Image defaults stay at the v0 values, including the moving tag `11.0-latest`: a changed default
  would roll the pod of every operator who relies on it.

## Research & Decisions

### Rendered comparison with the v0 module
**Context**: the v0 module produced the live objects, and a claim, a Service name or a selector
cannot change in place.
**Explored**: a v0 render and a v2 render for the same values (placeholder passwords), compared
object by object after a YAML parse; the three pod templates hashed with the selector label and
the password env source normalised.
**Decision**: ten v0 objects map to eleven v2 objects. Names, claim specs, Service ports and the
HTTPRoute are equal. The three pod templates hash equal after normalising the two intended
differences. The v2 render adds a `RollingUpdate` strategy on the Deployment and
`updateStrategy` on the StatefulSets, and two env Secrets in place of the one v0 Secret.
**Rationale**: the claims hold the data and their names derive from the instance and volume
names.

## Risks / Trade-offs

- The selector label differs from v0 -> documented in Impact; orphan and re-adopt.
- Passwords live in two Secrets and in `#config` as plain strings -> keep the values out of git;
  a rotation goes through the declaration.
- Removed `#config` fields break a values file that sets them -> listed in the proposal.

## Durable decisions

- The instance-name coupling, the env Secret and rotation rules, the update strategy value, the
  storage rules and the legacy-release handover hazards land in `seafile/DEPLOYMENT_NOTES.md`,
  written in section 1.
