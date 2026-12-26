# OPM Modules

Workspace-level OPM module definitions (CUE), published to `opmodel.dev/modules/*`.

`opmodel.dev/modules/*` carries business and enterprise modules only. The personal media and GPU fleet (Jellyfin, the arr stack, FileFlows, the GPU device plugins and exporters) moved in 2026-09 to [emil-jacero/opm-modules](https://github.com/emil-jacero/opm-modules) and publishes as `jacero.se/modules/<name>@v1`; its v1-train versions remain on this repo's `v1` branch.

## Branch model: one branch per OPM generation

This repo is split by OPM generation because the lines cannot share one CUE toolchain or catalog:

| Branch | OPM line | CUE language | Catalog dependencies | Status |
| --- | --- | --- | --- | --- |
| `main` (this one) | v2 | `v0.17.0` | `opmodel.dev/core@v1` (1.2.0 or later), `opmodel.dev/catalogs/opm@v4` or `@v5` per module | Active development. Versions are decided per module by release-please from conventional commits and stay stable SemVer. **Publishes on push**: the release workflow's publish sweep runs on every push to `main` and ships each module whose `identity.Version` GHCR does not hold yet, so a module publishes when the release-please PR that advances its version merges. |
| `v1` | v1 | `v0.17.0` | `opmodel.dev/core@v1`, `opmodel.dev/catalogs/opm@v1` | **Protected live maintenance line** — publishes on push (checksum-driven patch bumps via `versions.yml`). Fixes for the published v1 fleet go here. |
| `v0_legacy` | v0 | `v0.16.0` | `opmodel.dev/core/v1alpha1`, `opmodel.dev/opm/v1alpha1` | Frozen legacy line, maintenance only. |

A module on `main` builds on core major 1 from the release whose changelog entry names core 1.2.0. Such a release needs tools on core major 1: the opm CLI 1.0.0-beta.15 or later, and in a cluster the controller 1.0.0-beta.11 or later with a Platform on `opmodel.dev/catalogs/opm` 4.9.0 or later. An instance package that takes it pins the catalog 4.9.0 or later and imports core at major 1. An older opm CLI stops on such a release with `import failed`.

A module on catalog 5 (its `DEPLOYMENT_NOTES.md` says so) needs the opm CLI and the controller 1.5.0 or later, and a Platform that serves catalog 5 beside catalog 4. See [Move to catalog 5](https://open-platform-model.github.io/opmodel.dev/v1.5/docs/authoring/move-to-catalog-5/).

The v0 catalog schemas rely on CUE behavior removed in v0.17, the v1 catalog requires v0.17+, and the v2 line re-keys module identity (enhancements 0010/0011). Splitting the branches gives each line one toolchain, one dependency set, and an unambiguous publish pipeline.

New modules land here on `main` against the v2 line. A registry path may exist on several branches, but each branch publishes it at its own major (cross-train major separation — e.g. the v1 branch publishes `opmodel.dev/modules/jellyfin` at major v2, this branch at major v3); CI enforces that majors never collide across branches.

## Module anatomy (v2 line)

```text
<module-name>/
  cue.mod/module.cue      CUE module manifest — opmodel.dev/modules/<name>@<major>
  identity/identity.cue   committed identity package (ModulePath + Version, core #IdentityPackage)
  module.cue              module metadata + #config schema + debugValues
  components.cue          component definitions (catalog blueprints/traits/resources)
  README.md               usage, architecture, quick start
  DEPLOYMENT_NOTES.md     issues and fixes found during deployment
```

## Working here

- `AGENTS.md` — repo working rules and agent guidance (read first; includes the branch rules above in normative form).
- `DESIGN_PATTERNS.md` — reusable CUE patterns across modules.
- `Taskfile.yml` — `task fmt` / `task vet` / `task tidy` / `task check`. There is no publish task: publishing is CI's, through `opm module publish`.
- `release-please-config.json` / `.release-please-manifest.json` — per-module version decisions. release-please writes the manifest and the changelogs; `opm module version set` is the only writer of a module's `identity/identity.cue`.
