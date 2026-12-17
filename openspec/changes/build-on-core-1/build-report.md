# Build report: build-on-core-1

Base: main

The default branch is `main`. The local `main` stands behind the remote, so every diff of the
build compares with `origin/main` at `907c2a7`, which the branch has merged. The repo has no
specs (`repo.specs: off`), so the build ran with no test writer, no tests commit and no test
lock. The check command `task check:commit` is the test command.

This pull request builds section 1 only (`web_app`). The change is delivered as one pull
request per section. Section 2 waits for the release of `web_app` 1.1.0 and is built later on a
new branch, so its boxes stay open and the change is not archived here.

## Slices

- S1, web_app builds on core 1.2.0: `b49a75b` feat(web_app): build on core 1.2.0
  - `web_app/module.cue`: the import of core is `opmodel.dev/core@v1`, and the header comment
    reads "the core identity reshape".
  - `web_app/cue.mod/module.cue`: moved by `cue mod get opmodel.dev/core@v1.2.0
    opmodel.dev/catalogs/opm@v4.9.0` and `cue mod tidy`, not by hand. It lists core at major 1
    at `v1.2.0`, the catalog at `v4.9.0`, and no core at major 2.
  - The commit also carries the new lookups of five claims of the ledger (`questions.yaml`,
    `questions.yaml.sha256`), as the first commit of a build does.

## Checks of the slice

- `task check:commit`: exit 0, before the code commit.
- `task check`: exit 0 (run by the code writer; it formatted nothing).
- `opm module vet ./web_app` with the opm CLI v1.0.0-beta.17: exit 0, "Module valid (2 resources)".
- The render comparison (`evidence/01-moved-fleet-trial/compare.sh`), base tree `git archive
  907c2a7`, opm v1.0.0-beta.14 before and v1.0.0-beta.17 after: `| web_app | 2 | equal |
  e0e67ba8cbffbb90 |`, exit 0. Both CLI builds were checked against the `checksums.txt` of
  their releases.
- `opm module publish ./web_app --dry-run`: exit 2 with one refusal, "opmodel.dev/modules/web_app@v1
  already holds v1.0.6".
- The text search of `design.md` prints no line under `web_app/`.
- `git diff --name-only 907c2a7` lists the change folder, `web_app/module.cue` and
  `web_app/cue.mod/module.cue`, and no other path.

## Assumptions of the writers

- Code writer: the edits of `questions.yaml` and its hash that stood in the tree were the
  session's own, so the "no other path" check counts them as files of the change folder.
- Docs writer: the comments of `components.cue` and `identity/identity.cue` count as docs of
  `web_app`; none of them is false.
- Docs writer: "OPM v2 line" in the header of `web_app/module.cue` names the generation of the
  module form, not the major of core, so it stays true. The plan keeps those words.

## Bugs, fix slices and leads

- Bugs fixed: none. Bugs left: none. Fix slices: none.
- Lead: `web_app/module.cue` line 5 names the catalog as `opmodel.dev/catalogs/opm@v2`, while the
  module pins the catalog at major 4. The sentence was false before this change, and task 1.2
  allows one comment change only, so it stays.
- Lead: the first run of `task check:commit`, before any edit, failed once in `openspec:check`
  with "move-media-gpu-modules-to-jacero: 'Durable decisions' names no target". The next run,
  30 runs of `task openspec:check` and 200 runs of the script passed. The cause is not found.
  One candidate is a pipe in `.tasks/openspec-check.sh` (`printf | grep -q` under `pipefail`).
- Lead: the apply guidance of `openspec/config.yaml` says that pull requests here land as merge
  commits. The host allows only squash merges (claim 1 of the ledger).

## Disputed tests, guard tests, base and checkout failures

- Disputed tests: none. Guard tests: none (no tests in this repo).
- Base failures: none. Checkout failures: none. Every command ran as written.
- Failed checks: only the one run of the check command named under the leads, before the first
  writer. It did not come back.

## Stops

- None. The build ran section 1 and stopped by plan: section 2 is built after the release of
  `web_app` 1.1.0.

## Rules

- Project rules: i2c.yaml repo.rules.commit, repo.rules.release, AGENTS.md ## Text rules
- Check command: task check:commit, exit 0

## Docs

- No doc changed. The docs pass found no false sentence under `web_app/`. The sentences of
  `AGENTS.md`, `README.md`, `openspec/config.yaml` and `references/branches-and-versioning.md`
  that name core at major 2 stay until section 2, as the design says.

## Fix round

Base: main (diffs against `origin/main`, as in the build)

The first verify pass had one finding, and no question went to the owner.

- F1, from the code review, written standard `GLOSSARY.md`. Route: Fix. Outcome: fixed in
  `5d2fd2d` chore(openspec): use the glossary words in build-on-core-1.
  - The plan text used "an operator of a module" for the End-user (`proposal.md` lines 125,
    141 and 143), and "the old generation" for a line or a train (`proposal.md` line 39,
    `design.md` line 93). Both words are under Avoid in the glossary.
  - The writer wrote "End-user", "the v1 line" (`proposal.md` line 39) and "the v1 train"
    (`design.md` line 93). It fixed the same breach at two more places, where "consumer" stood
    for the person who takes a published module (`design.md` lines 30 and 292).
  - Kept on purpose: the sentence that the plan gives for `GLOSSARY.md` ("The name of a line is
    the generation of the module form, ..."), because it is the owner's answer word for word;
    the name "the consumer check" and its evidence path, because the OpenSpec config's form for
    the Delivery line uses that word; and the files that the ledger tool writes.
- Leads of the first pass: the catalog major 2 in the header of `web_app/module.cue` and in two
  other module READMEs; the merge-commit sentences of `openspec/config.yaml`; the rule of the
  constitution that pins move only by `task deps:update`, against the reference that allows
  `cue mod get` for a move across a major; "generation" and "consumer" in the planned glossary
  sentence and in the name of the check; the commit-type note in task 1.7; duplicated render
  logic in the two evidence scripts; the one unreproduced failure of `openspec:check`; the
  merge commit of `origin/main` with git's default title. Also "a new user of the opm CLI" in
  `proposal.md` line 139 ("user" is under Avoid for End-user), which the writer left.
- Writer assumptions: "the v1 train" fits `design.md` line 93, because the sentence is about a
  published release; "the v1 line" fits `proposal.md` line 39, because a branch builds a line.
- Project rules: i2c.yaml repo.rules.commit, repo.rules.release, AGENTS.md ## Text rules
- Check command: task check:commit, exit 0

### Answers

None.

## Fix round

Base: main (diffs against `origin/main`, as in the build)

This is one extra round for text only, by the owner's standing answer of 2026-12-12 for every
V1 change: "Is a second fix round allowed without asking, when all that is left is wrong text?"
"Yes". The second verify pass held one finding, and it was about the prose of the change folder.
No question went to the owner.

- F1, from the code review of the second pass, written standard `GLOSSARY.md` (term End-user,
  "user" under Avoid). Route: Fix. Outcome: fixed in `b9914a1` chore(openspec): name the
  end-user in build-on-core-1.
  - `design.md` line 68: "A user of a module" became "An End-user of a module".
  - `design.md` line 249: "A user on a CLI of the core 2 line" became "An End-user on a CLI of
    the core 2 line".
  - `design.md` line 293, the seam row: "A user on tools of the core 2 line" and "such a user"
    became "An End-user ..." and "such an End-user".
  - `proposal.md` line 133: "A user of such a CLI" became "An End-user on such a CLI".
  - `proposal.md` line 139: "As a new user of the opm CLI" became "As an End-user new to the opm
    CLI".
  - Kept on purpose: the heading `## User stories`, the name of a section of the OpenSpec form;
    and the ledger files, which the ledger tool writes and which hold the owner's words.
- Writer assumption: the person of the story on `proposal.md` line 139 renders a published
  module, so the person is an End-user and not a Module author.
- Project rules: i2c.yaml repo.rules.commit, repo.rules.release, AGENTS.md ## Text rules
- Check command: task check:commit, exit 0

### Answers

None.

# Build report: build-on-core-1, section 2

Base: main

The default branch is `main`. The local `main` stands behind the remote, so every diff of this
section compares with `origin/main` at `58e9623`, the base commit of the section, which holds
section 1 (open-platform-model/modules#85) and the release of `web_app` 1.1.0. The branch
`build-on-core-1-section-2` was made from it, with one plan commit `56ffde9`. The repo has no
specs, so the build ran with no test writer, no tests commit and no test lock.

This run resumed the build at slice S2, step (a). Section 1 and its commits are on `main`, and
its report stands above. This section does not hold the assumptions, bugs and failed checks of
the run of section 1.

## Slices

- S2, the other ten modules build on core 1.2.0, and the texts say so: `84c5dfb`
  feat(deps): build the modules on core 1.2.0
  - The import line of core and the two pins of `apprise`, `cert_manager`, `gotify`,
    `istio_ambient`, `k8up`, `linstor`, `metallb`, `metric_server`, `ntfy` and `seafile`. The
    pins moved by `cue mod get` and `cue mod tidy` in each module, not by hand.
  - The sentences of the table "The text of the modules" in 8 module READMEs and 3 header
    comments.
  - `AGENTS.md`, `README.md`, `GLOSSARY.md`, `openspec/config.yaml` and
    `references/branches-and-versioning.md`, as "The texts of the repo" and "Durable decisions"
    give them. In `openspec/config.yaml`, the merge-commit sentence is corrected in the apply
    guidance and in Principle VI.
  - The record of the consumer check, `evidence/02-consumer-check/README.md`.

## Checks of the slice

- The consumer check: the four commands exit 0, the CLI (v1.0.0-beta.17) reports `web_app` at
  1.1.0, the package pins core 1.2.0, the catalog 4.9.0 and `web_app` 1.1.0, and the output
  equals the output of 1.0.6 by beta.14 with the label lines of the module version left out.
- `opm module vet ./<name>` with the opm CLI v1.0.0-beta.17: exit 0 for each of the ten.
- The render comparison, base tree `git archive 58e9623`, opm v1.0.0-beta.14 before and
  v1.0.0-beta.17 after: `equal` for the ten modules and for `istio_ambient.values-full`,
  exit 0. The code writer ran it, and the session ran it again with the same rows.
- The text search of `design.md` prints one line, the Mentions rule of `AGENTS.md`.
- Each of the ten module files holds exactly one key of `opmodel.dev/core`, and the changed
  lines of each are the same as in `apprise/cue.mod/module.cue`.
- `git diff --name-only 58e9623 -- web_app .github` prints nothing.
- `task check`: exit 0. `task check:commit`: exit 0, before the code commit.
- `opm module publish ./<name> --dry-run` with v1.0.0-beta.17: exit 2 with one refusal for each
  of the ten, the version that the registry already holds.

## Assumptions of the writers

- Code writer: "path major v3" in the three header comments and READMEs follows the design
  table, checked against `ModulePath` in each `identity/identity.cue`.
- Code writer: the new paragraph of `README.md` stands on one line, as the table row above it.
- Docs writer: the schema `openspec/schemas/module-change/schema.yaml` is a doc, because it
  carries the same pin rule as `openspec/config.yaml`, which the change corrected.

## Bugs, fix slices and leads

- Bugs fixed: none. Bugs left: none. Fix slices: none.
- Lead: `cert_manager/README.md` line 4 and `k8up/README.md` line 4 name the catalog as
  `opmodel.dev/catalogs/opm@v2`, and `web_app/module.cue` line 5 too. The plan edits none of
  these sentences.
- Lead: `README.md` names "enhancements 0010/0011" with no reason in words. It predates this
  change.

## Disputed tests, guard tests, base and checkout failures

- Disputed tests: none. Guard tests: none (no tests in this repo).
- Base failures: none. Checkout failures: none. Every command ran as written.
- Failed checks: none.

## Stops

- One resume: this run started at slice S2, step (a), after section 1 merged and `web_app`
  1.1.0 was released, as the plan says.

## Rules

- Project rules: i2c.yaml repo.rules.commit, repo.rules.release, AGENTS.md ## Text rules
- Check command: task check:commit, exit 0

## Docs

- `b38bfe9` docs: name the move across a major in the task rules
  - `openspec/schemas/module-change/schema.yaml`: the rule on a dependency bump gains the
    sentence on a move across a major, as `openspec/config.yaml` has it.
  - `AGENTS.md`: the first point of the repository rules is wrapped again, with the same
    words, after the code commit shortened its first line.
  - The session took out one point that the docs writer first added to `AGENTS.md`, on a move
    across a major: no sentence of `AGENTS.md` was false without it, and the rule has its home
    in `references/branches-and-versioning.md`.

## Fix round

Base: main (diffs against `origin/main` at `58e9623`, as in the build)

The first verify pass of section 2 had three findings. No question went to the owner.

- F1, from the docs check and OpenSpec coherence (W2). Route: Fix. Outcome: fixed in `4e4c50d`
  docs(readme): say that the changelog entry names core 1.2.0.
  - `README.md` said that a module builds on core major 1 from "the release whose changelog
    entry reads `build on core 1.2.0`". Only `web_app` has that entry. The ten modules of this
    section get the title `feat(deps): build the modules on core 1.2.0`, which the plan fixes.
  - The words are now "the release whose changelog entry names core 1.2.0", in `README.md` and
    in the paragraph that `design.md` quotes under "The texts of the repo". This is what the
    decision of the change says: the title of each section names core 1.2.0.
- F2, from the verify rule on unasked work and OpenSpec coherence (W1). Route: Fix. Outcome:
  fixed in `d659b90` chore(openspec): drop the unasked line of the task schema.
  - The docs pass had added a sentence on a move across a major to the tasks instruction of
    `openspec/schemas/module-change/schema.yaml`. No task or design line asks for it. The file
    is again as it is on `origin/main`.
- P1, from the code review: the docs commit `b38bfe9` has no scope. Route: Past commit.
  Outcome: kept by the owner's standing answer of 2026-12-12 for every V1 change, "Is a branch
  commit with no scope kept too?" "Yes, keep them". The record is below.
- Leads of the first pass: "generation" in the glossary sentence that the plan gives (the
  owner's words, kept in section 1 too); "operator" in the first repository rule of
  `AGENTS.md`, which predates the change; the rule on a move across a major now stands in
  `openspec/config.yaml` twice and in the reference; the scope `deps` of the code commit, which
  the plan gives for a commit over ten module folders; the catalog at major 2 in
  `cert_manager/README.md`, `k8up/README.md` and `web_app/module.cue`; "enhancements 0010/0011"
  in `README.md`; the commit-type note in task 2.11.
- Writer assumptions: none.
- Project rules: i2c.yaml repo.rules.commit, repo.rules.release, AGENTS.md ## Text rules
- Check command: task check:commit, exit 0

### Answers

- Answer: past | b38bfe98b26147393da7e39be8ca8285afab6edb | keep | commit has no scope, owner's standing answer of 2026-12-12 | 2026-12-17T12:41Z
