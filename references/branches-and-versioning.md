# Branches, versioning and GHCR

Covers how a change picks its branch, how a module version and path major are chosen, how pins
move, how a module moves to another catalog major, and how GHCR versions are cleaned up. The branch table and the never-merge rule are in
`AGENTS.md`.

## Pick the branch

- A change for the live v1 fleet is a `v1` change. Check the branch before you scaffold anything.
- The legacy tree publishes `opmodel.dev/modules/jellyfin@v1` from a directory with a version
  suffix, and the v1 train's directory of the same module publishes `@v2`. Directory names differ,
  the registry path is the same.

## Major separation

When you promote a module from an older train, bump its path major past that train's line. A guard
in the release workflow (`.github/workflows/`) enforces the rule. `main`'s majors were chosen to dodge the
live v1 train, so some modules sit at a higher major than their history suggests. The rule retires
with the `v1` branch.

A proposal that moves a path major states it and says it obeys this rule.

## Fleet versioning

The fleet on `main` depends on the stable `opmodel.dev/core@v1` line, from 1.2.0. Each module
imports one major of `opmodel.dev/catalogs/opm`: `@v4` or `@v5`. Module versions are stable SemVer.

- A new path major must not collide with a major the `v1` train publishes.
- A `task deps:update` that crosses a core release whose changelog carries a `BREAKING CHANGE:`
  note needs this: read the note, re-render the affected modules and classify each one before you
  choose the commit type.

## Pins

`task deps:update` moves pins only within the major a dep already declares. A major-crossing bump
(for example `catalogs/opm` v2 to v4) is `cue mod get <path>@vN.0.0` and then `cue mod tidy` in each
module. That is the same pin writer the task wraps, not a hand edit. If tidy leaves the stale entry
of the old major (major-less imports are ambiguous with two majors present), remove that dep block
and rerun `cue mod tidy`. Check that exactly one entry for the path remains. After the crossing,
`task deps:update` owns in-major bumps again.

A move of `opmodel.dev/core` across a major has an order. First change the import of core in
`module.cue` to the new major. Then run `cue mod get` with the new core version and a catalog
release that is built on it, and `cue mod tidy`, in the module. `task deps:update` alone, with the
import untouched, takes the new catalog and leaves two core majors in the module file. Check that
exactly one entry of `opmodel.dev/core` remains. Render each module before and after the move, each
with a CLI on its own core major, and compare the two outputs. Name the tools that the moved
release needs in `README.md`.

## Move a module to catalog 5

A module moves alone, in its own change. The other modules stay on catalog 4. `gotify/` is the
example, with its `DEPLOYMENT_NOTES.md`.

Release class: with a `ReadWriteOnce` `persistentClaim`, the move is `feat!`, because the claim
object goes away and the operator must move the disk. It takes the next path major. Without such
a claim the objects stay the same, but the Platform needs catalog 5: the proposal states the class.

Run these in the module folder. `N` is the next major of the module.

```bash
sed -i -E 's#(opmodel\.dev/catalogs/opm/(resources|blueprints|traits))/v1(beta|alpha)1"#\1/v1\32"#' *.cue
cue mod get opmodel.dev/catalogs/opm@v5.0.0
cue mod edit --drop-require=opmodel.dev/catalogs/opm@v4
cue mod tidy
# Only for a new path major:
cue mod rename opmodel.dev/modules/<name>@vN
opm mod init opmodel.dev/modules/<name>@vN --dir . --yes
opm module version set N.0.0 .
cue mod tidy
```

`cue mod rename` comes first: `opm mod init` refuses a move while the module imports itself.

Check:

```bash
grep -rnE 'opmodel\.dev/catalogs/opm(@v4|/(resources|traits|blueprints)/v1(beta|alpha)1)' --include='*.cue' .
opm module vet .
opm module publish . --dry-run
```

The `grep` finds nothing when the module is done. Then render the published version and the new one
with the same name and values (`opm module build`), and compare them.

For a new path major:

- Write the version in the same change as the path: the two majors must agree. release-please
  computes the same version and keeps the manifest and the changelog.
- The pull request title must be `feat(<name>)!:`. Another type gives a version that the release
  workflow cannot write under the new path.
- The module publishes when this pull request merges, before the release pull request.
- Add `DEPLOYMENT_NOTES.md`: what to do before the upgrade, the claim names before and after, the
  new module path, and a link to
  [Move to catalog 5](https://open-platform-model.github.io/opmodel.dev/v1.5/docs/authoring/move-to-catalog-5/).
  Do not copy the steps of that page.

## GHCR cleanup

A GHCR package is per registry path. The package for a module carries the `v0_legacy` versions, the
`v1` versions and the `main` versions side by side, and `v1` keeps publishing into it. Delete
versions by id, tag by tag.

The tool is in `hack/`. It is a dry run by default, `--apply` deletes, and it deletes only the tags
in its table. Append every applied run to the deletion record in `hack/`: date, package, tags and
version ids. Deletions are irreversible, so that record is the audit trail.

## Pitfalls

- Choosing `fix(deps)` for a dep bump that crosses a breaking core release.
- Deleting a GHCR package to retire a train. Delete versions.

## Check before you finish

- [ ] The change targets the branch of the line it fixes.
- [ ] A path major that moves does not collide with a major of the other train.
- [ ] Each applied GHCR deletion is recorded in `hack/`.
