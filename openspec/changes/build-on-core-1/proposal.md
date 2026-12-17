## Why

The OPM tools build on `opmodel.dev/core@v1` since their December 2026 betas: the opm CLI from
1.0.0-beta.15 and the controller from 1.0.0-beta.11. Every module on `main` still builds on
`opmodel.dev/core@v2` at `v2.0.0-beta.4`. The released CLI cannot render them. The first steps
of the CLI README, `opm module build opmodel.dev/modules/web_app` and
`opm instance init web opmodel.dev/modules/web_app`, fail today. Core 1.2.0 holds the same
schema as the core 2 beta, so the fleet can move with no change to what it renders.

The tools reach 1.0.0 on core 1.2.0. The fleet must render with them before those tags.

## What Changes

Each of the 11 modules moves to `opmodel.dev/core@v1` at `v1.2.0` and to
`opmodel.dev/catalogs/opm@v4` at `v4.9.0`. The move of a module is two files: the import line of
core in `module.cue`, and the two pins in `cue.mod/module.cue`. No `#config` field, no default
and no rendered object changes. Nothing is **BREAKING** by the rule of the repo, and no path
major moves.

Delivery: one PR per section (the consumer check with the released opm CLI needs `opmodel.dev/modules/web_app` 1.1.0 after section 1)

- **`web_app/`** (section 1, release class `feat:`, 1.0.6 becomes 1.1.0)
  - The import line and the pins.
  - The header comment of `module.cue` no longer names core at major 2.
- **The consumer check**, between the sections: with the released CLI, from the registry, with a
  scratch home and no cluster, the first steps of the CLI README pass on `web_app` 1.1.0. A
  failure stops the change.
- **`apprise/`, `cert_manager/`, `gotify/`, `istio_ambient/`, `k8up/`, `linstor/`, `metallb/`,
  `metric_server/`, `ntfy/`, `seafile/`** (section 2, release class `feat:` for each, one commit
  over the ten folders)
  - The import line and the pins of each module.
  - The sentence of 8 module READMEs and of 3 header comments that names core at major 2.
- **The texts of the repo** (section 2): `AGENTS.md`, `README.md`, `GLOSSARY.md`,
  `openspec/config.yaml` and `references/branches-and-versioning.md` name
  `opmodel.dev/core@v1` as what the fleet builds on. `README.md` says which tools a module on
  core major 1 needs. The reference gains the order of a move of core across a major.

Left out: the opm CLI version that the workflows install (another pull request moves it), a
render step in CI (its own pull request, after the moves), the v1 line on the `v1`
branch, and the two folders that hold only a design text (`cdi`, `snapshot_controller`).

## Before / After

No `#config` field and no component changes. The change is in what each module imports and
pins. Shown for `web_app`; the other ten modules change the same lines.

**Before**

```cue
// web_app/module.cue
import (
	id "opmodel.dev/modules/web_app/identity"
	m "opmodel.dev/core@v2"
	res "opmodel.dev/catalogs/opm/resources/v1beta1"
)

// web_app/cue.mod/module.cue
deps: {
	"opmodel.dev/catalogs/opm@v4": {
		v: "v4.6.0"
	}
	"opmodel.dev/core@v2": {
		v: "v2.0.0-beta.4"
	}
}
```

**After**

```cue
// web_app/module.cue
import (
	id "opmodel.dev/modules/web_app/identity"
	m "opmodel.dev/core@v1"
	res "opmodel.dev/catalogs/opm/resources/v1beta1"
)

// web_app/cue.mod/module.cue
deps: {
	"opmodel.dev/catalogs/opm@v4": {
		v: "v4.9.0"
	}
	"opmodel.dev/core@v1": {
		v: "v1.2.0"
	}
}
```

The rendered objects are byte-equal before and after, for every module. The trial rendered
each module from its debug values with the last CLI on core major 2 and, after the move, with
the released CLI on core major 1: 2 to 45 objects per module, and 60 objects for the fuller
values file of `istio_ambient`. The record is `evidence/01-moved-fleet-trial/README.md`.

## Catalog contract

- `opmodel.dev/core@v1` at `v1.2.0`, and `opmodel.dev/catalogs/opm@v4` at `v4.9.0`, which is
  the first catalog release that is built on core major 1 and the newest release of its line.
- `task deps:update` MUST NOT run first. It moves a pin only inside the major that a module
  lists. With the import line untouched it takes the new catalog and leaves core at major 1 and
  at major 2 in one module file. The pins move with `cue mod get` and `cue mod tidy` in each
  module, after the import line, as `references/branches-and-versioning.md` says for a bump
  across a major.
- The change needs no catalog member that does not exist.
- The pin of `cue.dev/x/k8s.io@v0`, which five modules hold, does not move.

## Impact

| Module | Path major | Version now | After the release |
| --- | --- | --- | --- |
| `web_app` | 1 | 1.0.6 | 1.1.0 |
| `apprise` | 3 | 3.0.3 | 3.1.0 |
| `cert_manager` | 2 | 2.0.6 | 2.1.0 |
| `gotify` | 3 | 3.0.3 | 3.1.0 |
| `istio_ambient` | 2 | 2.0.6 | 2.1.0 |
| `k8up` | 4 | 4.0.3 | 4.1.0 |
| `linstor` | 1 | 1.1.0 | 1.2.0 |
| `metallb` | 3 | 3.1.0 | 3.2.0 |
| `metric_server` | 1 | 1.1.0 | 1.2.0 |
| `seafile` | 2 | 2.0.0 | 2.1.0 |
| `ntfy` | 3 | 3.0.3 | 3.1.0 |

The release tool decides each version from the commit type. The table is what `feat:` gives on
the versions of today.

What an End-user of a module has to do:

- Nothing changes in the config or in the rendered objects.
- The new minor needs tools on core major 1: the opm CLI 1.0.0-beta.15 or later, and in a
  cluster the controller 1.0.0-beta.11 or later with a Platform on the catalog 4.9.0 or later.
- An instance package that takes the new minor pins that minor and the catalog 4.9.0 or later,
  and imports core at major 1.
- A CLI of the core 2 line (1.0.0-beta.14 and older) cannot render the new minor. It stops with
  `import failed` and does not name the cause. An End-user on such a CLI who floats inside a major
  meets this. Those tools are betas, and a cluster names an exact version. The owner accepted
  this cost when the owner chose a minor.

## User stories

- As an End-user new to the opm CLI, I want the first steps of its README to pass on `web_app` with
  the released CLI, so that I can render a published module on my first try.
- As an End-user of a module, I want the new minor to render the same objects from the same
  config, so that taking it changes nothing in my cluster.
- As an End-user of a module, I want to read which tools a module on core major 1 needs, so that
  I move the tools and the module together.
- As a module author, I want the order of a move of core across a major written down, so that
  the next move does not leave two core majors in one module.

## Enhancement

None.

Tracking issue: open-platform-model/.github#38, the road to 1.0.0.
