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
