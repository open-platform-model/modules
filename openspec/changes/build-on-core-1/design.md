## Context

`proposal.md` gives the reason. This file gives the how.

- Each of the 11 modules names core in two places: one import line in `module.cue`, and one
  entry in `cue.mod/module.cue`. The catalog pin is one more entry of that file.
- No module has a transformer of its own, none depends on another module of the fleet, and
  the repo holds no test and no rendered-output fixture. `istio_ambient` ships a second values
  file, `testdata/values-full.cue`.
- The repo squashes every pull request to one commit that carries the pull request title, with
  a blank message. The release tool bumps each module whose folder that commit touches. Only
  `feat`, `fix`, `perf` and `revert` release.
- CI runs `task check` and, for each module, `opm module publish --dry-run`. It renders no
  module. The publish job on `main` pushes each module whose version the registry does not
  hold.
- Files touched in section 1: `web_app/module.cue`, `web_app/cue.mod/module.cue`.
- Files touched in section 2: `module.cue` and `cue.mod/module.cue` of the other ten modules;
  `README.md` of `apprise`, `gotify`, `ntfy`, `istio_ambient`, `linstor`, `metallb`,
  `metric_server` and `seafile`; and `AGENTS.md`, `README.md`, `GLOSSARY.md`,
  `openspec/config.yaml` and `references/branches-and-versioning.md`.
- No pattern of `DESIGN_PATTERNS.md` is used or changed.

## Goals / Non-Goals

**Goals:**

- Every module on `main` lists `opmodel.dev/core@v1` at `v1.2.0` and the catalog at `v4.9.0`,
  and no entry of core at major 2.
- Every module renders the same objects as before, shown by two renders of each module.
- `web_app` is published first and taken by one End-user before the other ten move.
- No text of the repo says that the fleet builds on core major 2 or on a prerelease core.

**Non-Goals:**

- No change to a `#config` field, a default, a component or a rendered object.
- No move of a path major, and no change on the `v1` branch.
- No change under `.github/`. The opm CLI that the workflows install moves in another pull
  request, and so does a render step in CI.
- No rewrite of a module README beyond the sentences that the move makes false.
- No new name for the line of `main`.

## Decisions

The decisions of this change are in `decisions.md`.

## Research & Decisions

### The move on a scratch copy of the fleet

**Context**: A move of core across a major changes the catalog under every transformer. The
plan promises a minor, so it MUST be known before the build that no rendered object changes,
and which commands make the move.

**Explored**: `evidence/01-moved-fleet-trial/README.md`. Every module was copied, moved with
the planned commands and rendered before and after. The check command ran on a tree with one
moved module. The two steps of the release workflow ran on the moved `web_app`.

**Decision**: The move of a module is the import line, then
`cue mod get opmodel.dev/core@v1.2.0 opmodel.dev/catalogs/opm@v4.9.0`, then `cue mod tidy`.
The proof of each section is the render comparison.

**Rationale**: For all 11 modules every command exits 0, the diff is the same two files, and
the rendered output is byte-equal. `cue mod tidy` drops core at major 2 by itself once the
import line is changed.

### What a commit body can carry

**Context**: An End-user of a module must learn that the new minor needs tools on core major 1.

**Explored**: The merge settings of the repo on the host, `release-please-config.json`, and
the changelogs of the modules.

**Decision**: The title of each section names core 1.2.0. `README.md` says once which tools a
module on core major 1 needs.

**Rationale**: The squash message is blank, so no commit body reaches `main`. A changelog
entry of a module is the title of the commit and a link, and nothing else.

### How the released CLI picks a published module

**Context**: The consumer check names no version. It passes only if the CLI takes the new
minor.

**Explored**: The source of the opm CLI at its release 1.0.0-beta.17
(`internal/modref/resolve.go`). Read, not run against a published 1.1.0.

**Decision**: The consumer check runs after `web_app` 1.1.0 is published, and section 2 does
not start before it passes.

**Rationale**: With no version, the CLI walks the majors of a module path from the highest
down. It takes the newest release of the first major whose module file lists core at the major
of the CLI. Today the newest release of major 1 of `web_app` lists core at major 2, so the CLI
skips it and takes a release of the v1 train. After the move the newest release of
major 1 lists core at major 1 alone.

## The form in files

### The move of one module

In `<module>/module.cue`, one line:

```cue
	m "opmodel.dev/core@v1"
```

Then, in the module folder:

```sh
cue mod get opmodel.dev/core@v1.2.0 opmodel.dev/catalogs/opm@v4.9.0
cue mod tidy
```

`cue.mod/module.cue` then holds these two entries, no entry of `opmodel.dev/core@v2`, and no
other changed line:

```cue
	"opmodel.dev/catalogs/opm@v4": {
		v: "v4.9.0"
	}
	"opmodel.dev/core@v1": {
		v: "v1.2.0"
	}
```

The module file MUST NOT be edited by hand, and `task deps:update` MUST NOT be run for this
move.

### The text of the modules

An edited sentence is made true as a whole. Where the same sentence holds a wrong path major or
a wrong catalog major, that word is corrected too. No other sentence changes.

| File | Now | After |
| --- | --- | --- |
| `web_app/module.cue`, header | `core@v2 identity reshape` | `the core identity reshape` |
| `apprise/module.cue`, `gotify/module.cue`, `ntfy/module.cue`, header | `path major v2 (…), core@v2 identity reshape` | `path major v3 (…), the core identity reshape` |
| `apprise/README.md`, `gotify/README.md`, `ntfy/README.md` | `path major v2, core v2 + catalog v2` | `path major v3, core v1 + catalog v4` |
| `istio_ambient/README.md` | `` `opmodel.dev/catalogs/opm@v2` + `opmodel.dev/core@v2` `` | `` `opmodel.dev/catalogs/opm@v4` + `opmodel.dev/core@v1` `` |
| `metallb/README.md` | `` `opmodel.dev/catalogs/opm@v2` + `opmodel.dev/core@v2` `` | `` `opmodel.dev/catalogs/opm@v4` + `opmodel.dev/core@v1` `` |
| `linstor/README.md`, `metric_server/README.md`, `seafile/README.md` | `` `opmodel.dev/core@v2` `` | `` `opmodel.dev/core@v1` `` |

The words "OPM v2 line" stay in every file. This is an assumption: no answer of the owner
names the line after the move.

### The texts of the repo

`AGENTS.md`:

- First paragraph: "A module consumes `opmodel.dev/core@v1` and `opmodel.dev/catalogs/opm@v4`".
- The row of `main` in the branch table: "CUE `v0.17.0`, `opmodel.dev/core@v1` from 1.2.0 and
  `opmodel.dev/catalogs/opm@v4`. Publishes on push. v2-line module work lands here."
- Repository rules, first point: "Module versions are stable SemVer." The words "while the
  fleet depends on the prerelease core line" go. The rest of the point stays.
- The Mentions rule keeps its example `opmodel.dev/core@v2`.

`README.md`:

- The row of `main` in the branch table: the catalog dependencies read "`opmodel.dev/core@v1`
  (1.2.0 or later), `opmodel.dev/catalogs/opm@v4`", and the status reads "stay stable SemVer"
  without "on the beta core".
- One new paragraph after the table: "A module on `main` builds on core major 1 from the
  release whose changelog entry reads `build on core 1.2.0`. Such a release needs tools on core
  major 1: the opm CLI 1.0.0-beta.15 or later, and in a cluster the controller 1.0.0-beta.11
  or later with a Platform on `opmodel.dev/catalogs/opm` 4.9.0 or later. An instance package
  that takes it pins the catalog 4.9.0 or later and imports core at major 1. An older opm CLI
  stops on such a release with `import failed`."

`GLOSSARY.md`, the term Line, one new sentence: "The name of a line is the generation of the
module form, not the major of core: `main` builds on `opmodel.dev/core@v1`."

`openspec/config.yaml`, the context block: "published contracts (`opmodel.dev/core@v1`,
`opmodel.dev/catalogs/*`)".

`openspec/config.yaml`, two sentences that are not true (the owner's answer at the result gate
of section 1):

- The pin rule, in Principle I and in the tasks rule on a dependency bump. Each keeps
  `task deps:update` as the writer of a pin inside a major, and gains the exception: "A move
  across a major is `cue mod get` and `cue mod tidy` in the module, as
  `references/branches-and-versioning.md` says." A hand edit stays forbidden in both.
- The delivery rule, the sentence "PRs here land as merge commits, so every section commit
  reaches release-please on its own; a commit spanning several module directories bumps each
  of them." It reads: "PRs here land as squash commits, so the pull request title is the one
  commit that reaches release-please; it bumps each module directory that the pull request
  touches." The same correction goes to any other sentence of the file that says pull requests
  land as merge commits.

`references/branches-and-versioning.md`:

- The section "Fleet versioning on the beta core" gets the heading "Fleet versioning". Its
  first paragraph reads: "The fleet on `main` depends on the stable `opmodel.dev/core@v1` line,
  from 1.2.0, and on the stable `opmodel.dev/catalogs/opm@v4`. Module versions are stable
  SemVer." The point on a new path major stays. The point on the core beta loses its first
  sentence and starts: "A `task deps:update` that crosses a core release whose changelog
  carries a `BREAKING CHANGE:` note needs this:".
- The section Pins gains the paragraph of "Durable decisions" below.

## The consumer check

It runs after `web_app` 1.1.0 is published and before any other module moves. It uses the opm
CLI release that the workflows install, in a new scratch folder that is inside no CUE module,
with a scratch home, without `OPM_CONFIG` and `KUBECONFIG`, and with `OPM_REGISTRY` and
`CUE_REGISTRY` set to `opmodel.dev=ghcr.io/open-platform-model,registry.cue.works`. It reads no
cluster and publishes nothing.

```sh
opm module build opmodel.dev/modules/web_app -o yaml
opm instance init web opmodel.dev/modules/web_app -n demo
opm instance vet web/instance.cue --offline
opm instance build web --offline -o yaml
```

It passes when all of these hold:

- Each command exits 0.
- The first command reports `web_app` at 1.1.0. Its output equals the output of the 1.0.6
  release, rendered by the opm CLI 1.0.0-beta.14 with `--version 1.0.6`, when the lines of the
  label `module.opmodel.dev/version` are left out of both. A rendered object carries the
  version of its module in that label, so the output of a new release never equals the output
  of the release before it byte for byte. This was measured on the published `web_app` 1.1.0.
- `web/cue.mod/module.cue` pins `opmodel.dev/modules/web_app@v1` at `v1.1.0`,
  `opmodel.dev/core@v1` at `v1.2.0` and the catalog at `v4.9.0` or later, and no core at
  major 2. `web/instance.cue` imports core at major 1.
- The last command prints two objects, a Deployment and a Service.

The record is `evidence/02-consumer-check/README.md` in the change folder: each command, its
exit status, the version that the CLI reports and the pins of the written package. A failure
stops the change before section 2. Today the first two commands fail, so a pass proves the
release.

## Delivery

- The change has two sections, and each is one pull request. The repo squashes, so each
  section reaches `main` as one commit with the pull request title.
- The first pull request holds the plan and section 1. Its title is
  `feat(web_app): build on core 1.2.0`. The release tool then proposes `web_app` 1.1.0 alone,
  because no other module folder is touched. The change stays active on `main`.
- The second pull request holds section 2 and the archive of the change. Its title is
  `feat(deps): build the modules on core 1.2.0`. It MUST change no file under `web_app/`: a
  `feat` commit that touches that folder cuts a second release of `web_app`.
- Section 2 is built on a new branch from `main`, after the first pull request has merged and
  `web_app` 1.1.0 is published.
- The plan gate sees the plan once, before section 1. The result gate sees each section before
  its pull request is pushed: the diff of section 1 after its build, and the diff of section 2
  after its build.
- Between the two merges the texts of the repo still say core major 2 while `web_app` builds on
  core major 1. Section 2 corrects them when the last module has moved.

## After the last release

The read of the fleet stands outside the commits of this change. The session that runs the
road to 1.0.0 makes it when the ten minors are published, and records it with the road. For
each of the 11 modules, in a scratch folder, with a scratch home and no cluster:

```sh
opm module build opmodel.dev/modules/<name> -o yaml
```

The read passes when the CLI reports the new minor of the module, the command exits 0, and
the output equals the output of the release before it, rendered by the opm CLI 1.0.0-beta.14
with that version named, when the lines of the label `module.opmodel.dev/version` are left
out of both. The hash of the trial does not serve here: it holds the old version in that
label.

## Risks / Trade-offs

- [An End-user on a CLI of the core 2 line floats onto the new minor and gets `import failed` with
  no cause] -> Accepted by the owner with the choice of a minor. `README.md` names the tools
  that the new minor needs.
- [The release tool proposes another version than the table of the proposal] -> The release
  pull request shows each version before anything is published. A wrong bump is seen there and
  is not merged.
- [The publish of a moved module fails in the release workflow] -> The trial ran the version
  set and the publish dry run on the moved `web_app` at 1.1.0, and both passed. A real publish
  was not run. `web_app` goes first and alone, so a fault shows on one small module.
- [The consumer check fails after `web_app` 1.1.0 is published] -> Section 2 does not start. A
  published version cannot be taken back: the fix is the next release of the module or a beta
  of the tool.
- [Another pull request with a `feat` or `fix` title lands on a module between the sections]
  -> It rides the same release pull request. The version of that module is then decided by
  both commits.
- [A sentence is wrong in words that the search does not find] -> The search covers the paths
  `core@v2` and `core v2` and the words on a prerelease core. A reader finds the rest.

## Durable decisions

- **The order of a move of core across a major** lands in
  `references/branches-and-versioning.md`, in the section Pins: "A move of `opmodel.dev/core`
  across a major has an order. First change the import of core in `module.cue` to the new
  major. Then run `cue mod get` with the new core version and a catalog release that is built
  on it, and `cue mod tidy`, in the module. `task deps:update` alone, with the import
  untouched, takes the new catalog and leaves two core majors in the module file. Check that
  exactly one entry of `opmodel.dev/core` remains. Render each module before and after the
  move, each with a CLI on its own core major, and compare the two outputs. Name the tools
  that the moved release needs in `README.md`."
- **The core line that the fleet builds on** lands in the same file, in the section on fleet
  versioning, with the words that "The texts of the repo" gives above.

## Seam map

Settled at Architecture design.

| Part | Its tests go through | Catches | Misses | Outside systems |
| --- | --- | --- | --- | --- |
| The moved module | `task check:commit`, and `opm module vet ./<name>` with the opm CLI that the workflows install | A module that does not vet or is not formatted, an import that does not resolve, a module that the kernel does not load | A module that vets and renders another object; a module file that still lists core at major 2 beside major 1 and still vets | The registry: the real GHCR, read only. The CLI: the real release |
| The rendered objects | The render comparison: `evidence/01-moved-fleet-trial/compare.sh` on the tree of the base commit and on the built tree | An object that is added, lost or changed in any byte, for the debug values of each module and the fuller values file of `istio_ambient` | A difference that shows only with other values | The registry: the real GHCR, read only. Two real releases of the CLI |
| The publish gates | `opm module publish ./<name> --dry-run` with the opm CLI that the workflows install | A module that a gate of the publish refuses | A fault of the real push | The registry: the real GHCR, read only |
| The text that names the core line | A search of the tree for `core@v2`, `core v2`, `prerelease core` and `beta core`, with a written list of the places that stay | A live sentence that still names core at major 2 or a prerelease core as the base of the fleet | A sentence that is wrong in other words | None |
| What GitHub releases and publishes | Not proven by a test | Nothing | That the release pull request proposes the next minor of each touched module and of no other, and that the publish job pushes it: no check of the repo can start the release tool or the publish job. The release pull request shows each version before anything is published. | GitHub Actions and the release tool, seen only after a merge |
| What an End-user gets from the registry | Not proven by a test | Nothing | That the released CLI takes the new minor with no version named and renders it: an End-user reads the published module, and nothing is published before the merge. The consumer check runs on `web_app` 1.1.0 before section 2, and the read of the fleet runs after the last release. | The registry and the released CLI, seen only in those two runs |
| An End-user on tools of the core 2 line | Not proven by a test | Nothing | That such an End-user gets a clear error: a CLI of the core 2 line stops on a moved module with `import failed`. The trial measured it, and the road accepts it. | None |

No behaviour of this change holds a critical mark in the ledger: a mark stands on a
requirement of a spec, and this repo has no specs. Two behaviours are a public contract all
the same, and the rows hold them. That every module renders the same objects is the second
row. That no `#config` field changes is seen in the diff, which holds one import line of each
`module.cue` and no line of a config.

The owner's answers against the rows. That each module gets a minor and no other bump is the
fifth row, which no test proves; the type `feat` and the folders of each commit are seen in the
diff. That the other ten move in one pull request is the cut. That the consumer check is the
first steps of the CLI README with no cluster is the sixth row.

## Interface sheet

Settled at Program design.

### The moved module

- **Names:** the import path `opmodel.dev/core@v1`. The keys `"opmodel.dev/core@v1"` with
  `v: "v1.2.0"` and `"opmodel.dev/catalogs/opm@v4"` with `v: "v4.9.0"` in
  `<name>/cue.mod/module.cue`. `cue mod get` and `cue mod tidy`, run in the module folder.
  `task check:commit`. `opm module vet ./<name>`.
- **What a caller must know:**
  - `cue` and `task` read the registry from `CUE_REGISTRY`, and the CLI from `OPM_REGISTRY`.
    Both are `opmodel.dev=ghcr.io/open-platform-model,registry.cue.works`. No local registry is
    used.
  - Order: the import line first, then `cue mod get`, then `cue mod tidy`.
  - Result: `task check:commit` exits 0, also on a tree where only some modules are moved,
    because it vets each module by itself. `opm module vet` exits 0.
  - Error: `task check:commit` fails when a module is not formatted or does not vet. The output
    names the module.
  - Error: after `cue mod tidy`, a key `opmodel.dev/core@v2` in a module file means that a file
    of the module still imports core at major 2.
  - Error: `opm module vet` with a CLI of the core 2 line exits 2 with `import failed` on a
    moved module. The start state of section 1 prevents it.
- **What it hides:** nothing. No field and no component changes its shape.

### The rendered objects

- **Names:** `bash evidence/01-moved-fleet-trial/compare.sh <base tree> <moved tree> <opm on
  core 2> <opm on core 1> <out folder> <module>...`, run from the change folder or with the
  full path of the script. The base tree is the repo at the base commit of the section, for
  example from `git archive <base commit> | tar -x -C <folder>`. `<opm on core 2>` is the
  released opm CLI 1.0.0-beta.14. `<opm on core 1>` is the release that the workflows install.
- **What a caller must know:**
  - The script renders each named module in both trees with `opm module build . -o yaml`, from
    the debug values of the module, and a module with `testdata/values-full.cue` a second time
    with that file. It runs the CLI with a scratch home and without `OPM_CONFIG` and
    `KUBECONFIG`. It writes only into the out folder, which MUST be outside the checkout.
  - Result: one row for each render, with the count of objects, the word `equal` and the first
    16 characters of the sha256 of the output. Exit 0 when every row is `equal`.
  - Error: exit 1 and a row with `DIFFERS` when an output differs or a render fails. The out
    folder then holds both outputs and both error files of that row.
  - The two builds of the CLI are release assets of the CLI repo. Check each against its
    `checksums.txt` before use.
- **What it hides:** how the CLI makes an instance around a module.

### The publish gates

- **Names:** `opm module publish ./<name> --dry-run`, with the opm CLI that the workflows
  install. The step "Publish gates dry-run" of the job `Validate modules`.
- **What a caller must know:**
  - The dry run pushes nothing.
  - Result: on a pull request the committed version is already published, so the dry run exits
    2 with one refusal that says the registry already holds the version. The step accepts
    exactly that.
  - Error: any other refusal, or more than one, fails the step.
- **What it hides:** how the CLI checks the identity and loads the module.

### The text that names the core line

- **Names:** `git grep -n -E 'core@v2|core v2|prerelease core|beta core' -- . ':!*/CHANGELOG.md' ':!openspec/changes'`.
- **What a caller must know:**
  - Result after section 1: no line under `web_app/`.
  - Result after section 2: one line, the Mentions rule of `AGENTS.md`, which names
    `opmodel.dev/core@v2` as an example of a glued `@`.
  - The changelogs and the change folders are history and are not searched.
- **What it hides:** nothing.

## Libraries

Settled at Program design.

- cue `opmodel.dev/core` v1.2.0, known. Its version changes from v2.0.0-beta.4 on module major 2
  to v1.2.0 on module major 1. It was not checked: it is a module of the org's own registry,
  which the library check does not read.
- cue `opmodel.dev/catalogs/opm` v4.9.0, known. Its version changes from v4.6.0. It was not
  checked: it is a module of the org's own registry, which the library check does not read.

## Docs

Settled at Slices and tests.

### New

- A reader must learn which tools a module on core major 1 needs, and how to tell such a
  release: `README.md`.
- A reader must learn the order of a move of core across a major, and that the pin task alone
  leaves two core majors: `references/branches-and-versioning.md`.
- A reader must learn that the name of a line is not the major of core: `GLOSSARY.md`.

### Changed

- Which core the fleet builds on. Search the docs for `core@v2` and `core v2`.
- That the core line of the fleet is stable. Search the docs for `prerelease core`, `beta core`
  and `(beta)`.

### Retired

- `opmodel.dev/core@v2` as what a module on `main` consumes.

### Removed

none

## Slices

### S1: web_app builds on core 1.2.0

Delivers: `web_app` imports core from module major 1 and pins core 1.2.0 and the catalog 4.9.0, with no entry of core at major 2; it renders the same two objects as before; the checks of the repo and the publish gates pass on it
Seam: The moved module; The rendered objects; The publish gates; The text that names the core line
May affect: none
Depends on: none
Done when: `web_app/cue.mod/module.cue` lists `opmodel.dev/core@v1` at `v1.2.0`, the catalog at `v4.9.0` and no key of core at major 2; `task check:commit` passes; `opm module vet ./web_app` exits 0 with the opm CLI that the workflows install; the render comparison prints `equal` for `web_app` with 2 objects; `opm module publish ./web_app --dry-run` has one refusal, the version that the registry already holds; and the text search prints no line under `web_app/`.
Evidence: `evidence/01-moved-fleet-trial/README.md` (outside tool: the move of every module on a scratch copy, both renders, the check command on a tree with one moved module, and the two steps of the release workflow on the moved `web_app`)

### S2: The other ten modules build on core 1.2.0, and the texts say so

Delivers: The first steps of the CLI README pass on the published `web_app` 1.1.0; each of the other ten modules imports core from module major 1 and pins core 1.2.0 and the catalog 4.9.0 alone; each renders the same objects as before; no text of the repo names core at major 2 or a prerelease core as the base of the fleet; `README.md` names the tools that a module on core major 1 needs; the reference holds the order of a move of core across a major
Seam: The moved module; The rendered objects; The publish gates; The text that names the core line
May affect: none
Depends on: S1
Done when: `evidence/02-consumer-check/README.md` shows exit 0 for the four commands of the consumer check and `web_app` at 1.1.0; each of the ten module files lists `opmodel.dev/core@v1` at `v1.2.0`, the catalog at `v4.9.0` and no key of core at major 2; `task check:commit` passes; `opm module vet` exits 0 for each of the ten; the render comparison prints `equal` for the ten modules and for the fuller values of `istio_ambient`; the publish dry run of each of the ten has one refusal, the version that the registry already holds; the text search prints one line, the Mentions rule of `AGENTS.md`; `README.md` names the opm CLI 1.0.0-beta.15 and the controller 1.0.0-beta.11; `references/branches-and-versioning.md` holds the order of a move of core across a major; and `git diff --name-only <base of the section> -- web_app` prints nothing.
Evidence: `evidence/01-moved-fleet-trial/README.md` (outside tool: the move of every module on a scratch copy, both renders, and the check that a render by module path equals a local render)
