# Decisions

The ledger tool printed this file from questions.yaml. Do not edit it: the next print writes it again.

## Least confident

### Where does a user of a module read what the new minor needs?

> The title of each section names core 1.2.0, so the changelog line of each module says it; the README of the repo says once which tools a module on core major 1 needs

**Doubt:** A user who reads only the changelog of one module sees 'build on core 1.2.0' and no tool version, and may not open the README of the repo.

### Which text does the change correct?

> Each sentence that says the fleet or a module builds on core major 2 or on a prerelease core; an edited sentence is made true as a whole, so a wrong path major or catalog major in the same sentence is corrected too

**Doubt:** The owner may want the smallest diff, with only the words on core changed, and take a corrected path major or catalog major in the same sentence as unasked work.

### Where does the read of the whole fleet after the last release stand?

> Outside the commits of the change: the session that runs the road makes it after the ten minors are published, with the commands that the design gives, and records it with the road; the archive rides the pull request of section 2

**Doubt:** With the read outside the change, the archived change holds no record that the ten published minors resolve and render from the registry.

### Is the render comparison a file of the repo?

> No: its commands stand in the design, and the script that ran them in the trial stands in the evidence of the change

**Doubt:** The verify run must fetch two released builds of the cli and run a script from the evidence folder, which is more hand work than a task of the repo.

### What do the texts call the line of main after the move?

> The name stays 'the OPM v2 line', and the glossary says in one sentence that the name is the generation of the module form, and that the line builds on core major 1

**Doubt:** A reader of 'the OPM v2 line' beside an import of core at major 1 may take the name for the core major, and only the owner can say whether the line gets a new name.

## Product design

| Decision | Decided | By |
| --- | --- | --- |
| Does a moved module get a new minor or a new major? | A new minor of each module | owner |
| After web_app, how do the other ten modules move? | One pull request, one release with ten minors | owner |
| What is the one-consumer check of web_app? | The first steps of the cli README, from the registry, with no cluster | owner |
| Which releases of core and of the catalog do the modules pin? | Core 1.2.0 and the catalog 4.9.0, the releases that the trial measured | agent |
| Where does a user of a module read what the new minor needs? | The title of each section names core 1.2.0, so the changelog line of each module says it; the README of the repo says once which tools a module on core major 1 needs | agent |
| Which text does the change correct? | Each sentence that says the fleet or a module builds on core major 2 or on a prerelease core; an edited sentence is made true as a whole, so a wrong path major or catalog major in the same sentence is corrected too | agent |
| What stays out of the change? | The cli version that the workflows install, the render step in CI, the old generation on the v1 branch, the two folders that hold only a design text, the unarchived changes of other work, and the sentence of the OpenSpec config on merge commits | agent |
| What do the texts call the line of main after the move? | The name stays 'the OPM v2 line', and the glossary says in one sentence that the name is the generation of the module form, and that the line builds on core major 1 | agent |

### Does a moved module get a new minor or a new major?

> A new minor of each module

**Why:** Decided on 2026-12-12 for the road to 1.0.0: each module gets a new minor, not a new major.

**Not chosen:**

- A new major of each module, with a new module path: Eleven new paths for a change that alters no object and no config field

---

### After web_app, how do the other ten modules move?

> One pull request, one release with ten minors

**Why:** recommendation: The move was measured on all ten with equal output.

**Not chosen:**

- One pull request and one release for each module: Ten pull requests and ten releases for a move that was measured equal for all

---

### What is the one-consumer check of web_app?

> The first steps of the cli README, from the registry, with no cluster

**Why:** recommendation: The steps fail today for the reason that the move removes.

**Not chosen:**

- Those steps, and a deploy of web_app on a throwaway cluster with the released controller: A cluster for a module whose rendered objects are equal

---

### Which releases of core and of the catalog do the modules pin?

> Core 1.2.0 and the catalog 4.9.0, the releases that the trial measured

**Why:** 4.9.0 is the newest release of the catalog on its 4.x line, and core 1.2.0 is the release that the tools build on. The trial rendered every module on this pair with equal output. The commands name both versions, so a newer release at build time changes nothing by itself.

**Not chosen:**

- Whatever is newest when the build runs: A release that the trial did not measure would land with no render comparison of its own behind the plan

---

### Where does a user of a module read what the new minor needs?

> The title of each section names core 1.2.0, so the changelog line of each module says it; the README of the repo says once which tools a module on core major 1 needs

**Why:** The repo squashes with a blank message, so no commit body reaches main, and the changelog of a module holds the title of the commit and nothing else. The road's design placed the note in the commit body; that place does not exist in this repo.

**Not chosen:**

- A message given at merge time, so that the commit on main has a body: The release tool prints only the title line into the changelog, and a body line of a wrong shape makes it drop the commit
- A new note in each module folder: Eleven copies of one sentence, and web_app has no README or notes file to hold it

---

### Which text does the change correct?

> Each sentence that says the fleet or a module builds on core major 2 or on a prerelease core; an edited sentence is made true as a whole, so a wrong path major or catalog major in the same sentence is corrected too

**Why:** The road's design says: only the lines that became false. A sentence that the change touches and leaves half wrong is a finding of the next reader.

**Not chosen:**

- Only the words that name core major 2, with every other word of the sentence left as it is: Three module READMEs and four header comments would keep a wrong path major or catalog major in the sentence that the change edits
- A rewrite of the module READMEs: The road corrects only what the move makes false; a rewrite is other work

---

### What stays out of the change?

> The cli version that the workflows install, the render step in CI, the old generation on the v1 branch, the two folders that hold only a design text, the unarchived changes of other work, and the sentence of the OpenSpec config on merge commits

**Why:** The owner decided the first three for the road: another pull request moves the cli of CI, the render step comes after the moves as its own pull request, and the v1 branch is not moved. The other three are not made false by this move.

---

### What do the texts call the line of main after the move?

> The name stays 'the OPM v2 line', and the glossary says in one sentence that the name is the generation of the module form, and that the line builds on core major 1

**Why:** This is an assumption: no answer of the owner names the line, and only the owner can rename it. The plan keeps the name, so that the text diff stays small, and the plan gate shows the question. The glossary holds the term Line, so the sentence stands there.

**Not chosen:**

- A new name for the line in every text and in the glossary: A rename touches the glossary, the branch table, every module README and the name of the v1 branch beside it, which is more than the move asks for

---

### Critical behaviours

No behaviour of this change is marked as critical.

## Architecture design

| Decision | Decided | By |
| --- | --- | --- |
| What are the parts of the change? | The moved module (one import line and the module file of each module); the rendered objects of each module; the publish gates; the text that names the core line; what GitHub releases and publishes; what a consumer gets from the registry; a user on tools of the core 2 line | agent |
| How is the change delivered? | One change with two sections, each in a pull request of its own: web_app, then the other ten; the plan and section 1 ride the first pull request, and the change stays active on main until the second one archives it | agent |
| Where does the read of the whole fleet after the last release stand? | Outside the commits of the change: the session that runs the road makes it after the ten minors are published, with the commands that the design gives, and records it with the road; the archive rides the pull request of section 2 | agent |
| Test seam of the moved module: where is a moved module checked? | The check command of the repo, task check:commit, and opm module vet in the module folder with the released cli on core 1 | agent |
| Test seam of the rendered objects: where is it shown that a module renders the same objects? | The render comparison: the module at the base commit rendered with the last cli on core 2, the moved module rendered with the released cli on core 1, compared byte for byte | agent |
| Test seam of the publish gates: where are the gates of a publish checked? | opm module publish with --dry-run for each touched module, with the cli that the workflows install | agent |
| Test seam of the text: where is it shown that no text names core major 2 as the base of the fleet? | A search of the tree for core at major 2, with a written list of the places that stay | agent |
| Test seam of what GitHub releases and publishes: can a check of the repo show the release? | Not proven by a test: the release pull request shows the proposed versions, and the publish job shows what it pushed | agent |
| Test seam of what a consumer gets from the registry: can a check of the repo show it? | Not proven by a test: the session that runs the road runs the consumer check after web_app 1.1.0 is published, and the read of the fleet after the ten minors are published | agent |
| Test seam of a user on tools of the core 2 line: is that user checked? | Not proven by a test: a cli of the core 2 line fails on a moved module with an error that does not name the cause, and the road accepts it | agent |
| Gap check: which seam catches that each module gets a new minor and no other bump? | No seam of the repo: it is not proven by a test. The commit type feat makes the release tool propose a minor, and section 2 changes no file under web_app, so web_app gets no second bump; the release pull request shows the result before anything is published | agent |

### What are the parts of the change?

> The moved module (one import line and the module file of each module); the rendered objects of each module; the publish gates; the text that names the core line; what GitHub releases and publishes; what a consumer gets from the registry; a user on tools of the core 2 line

**Why:** The move of a module is two files. Everything else is what must stay equal, or what follows the merge.

---

### How is the change delivered?

> One change with two sections, each in a pull request of its own: web_app, then the other ten; the plan and section 1 ride the first pull request, and the change stays active on main until the second one archives it

**Why:** The OpenSpec config of the repo allows one pull request per section when a consumer must pick up a published version in the middle of the change. That is the case: the consumer check reads web_app 1.1.0 from the registry between the sections.

**Not chosen:**

- Two changes, one for web_app and one for the other ten: Two plans and two archives for one decision and one measured move
- One pull request with both sections: The consumer check needs the published web_app 1.1.0 before the other ten move, and one pull request publishes all eleven at once

---

### Where does the read of the whole fleet after the last release stand?

> Outside the commits of the change: the session that runs the road makes it after the ten minors are published, with the commands that the design gives, and records it with the road; the archive rides the pull request of section 2

**Why:** The read needs the published minors, and they exist only after the pull request of section 2 and its release pull request have merged. The archive commit rides the implementing pull request by the rule of the repo, so the read cannot stand before it.

**Not chosen:**

- A third section with a third pull request, which holds the record of the read and the archive: A third pull request that changes no module, and the fleet stays in an active change after its last release

---

### Test seam of the moved module: where is a moved module checked?

> The check command of the repo, task check:commit, and opm module vet in the module folder with the released cli on core 1

**Why:** The repo has no tests. Its check command formats and vets every module against the registry, and the cli loads the module as the kernel does. The repo checks a module at no other seam.

---

### Test seam of the rendered objects: where is it shown that a module renders the same objects?

> The render comparison: the module at the base commit rendered with the last cli on core 2, the moved module rendered with the released cli on core 1, compared byte for byte

**Why:** The promise of a minor is that no object changes. Only the two renders show it.

**Not chosen:**

- A reading of the diff alone: A pin move changes the catalog under every transformer, and no reading of two files shows what the transformers print

---

### Test seam of the publish gates: where are the gates of a publish checked?

> opm module publish with --dry-run for each touched module, with the cli that the workflows install

**Why:** It is the step that CI runs on every pull request and the gate of each task section by the rule of the repo.

---

### Test seam of the text: where is it shown that no text names core major 2 as the base of the fleet?

> A search of the tree for core at major 2, with a written list of the places that stay

**Why:** A text has no other check in this repo. The search finds a sentence that names the path, and it misses a sentence that is wrong in other words.

---

### Test seam of what GitHub releases and publishes: can a check of the repo show the release?

> Not proven by a test: the release pull request shows the proposed versions, and the publish job shows what it pushed

**Why:** No check of the repo can start the release tool or the publish job. The trial ran the two steps that the workflow runs on a moved module, the version set and the publish dry run at the new version, and both passed.

---

### Test seam of what a consumer gets from the registry: can a check of the repo show it?

> Not proven by a test: the session that runs the road runs the consumer check after web_app 1.1.0 is published, and the read of the fleet after the ten minors are published

**Why:** A consumer reads the published module, and nothing is published before the merge. The source of the cli says that it takes the newest release of the highest major whose module file lists core at the major of the cli; that was read, not run.

---

### Test seam of a user on tools of the core 2 line: is that user checked?

> Not proven by a test: a cli of the core 2 line fails on a moved module with an error that does not name the cause, and the road accepts it

**Why:** The trial measured it: the cli 1.0.0-beta.14 stops on a moved module with 'import failed'. Those tools are betas, a cluster names an exact version, and the owner chose a minor with this cost known.

---

### Gap check: which seam catches that each module gets a new minor and no other bump?

> No seam of the repo: it is not proven by a test. The commit type feat makes the release tool propose a minor, and section 2 changes no file under web_app, so web_app gets no second bump; the release pull request shows the result before anything is published

**Why:** The version is decided by the release tool on GitHub from the title of the squashed commit and the folders it touches. A check of the diff shows the type and the folders, and nothing in the repo runs the release tool.

## Program design

| Decision | Decided | By |
| --- | --- | --- |
| Which commands move the pins of a module across the core major? | In the module folder, after the import line is changed: cue mod get with the two versions, then cue mod tidy; never a hand edit of the module file, and never the pin task of the workspace | rule |
| Is the render comparison a file of the repo? | No: its commands stand in the design, and the script that ran them in the trial stands in the evidence of the change | agent |
| Which library versions change? | In each module: opmodel.dev/core from v2.0.0-beta.4 at major 2 to v1.2.0 at major 1, and opmodel.dev/catalogs/opm at major 4 from v4.6.0 to v4.9.0; the pin of cue.dev/x/k8s.io stays | agent |
| What does the build do when the start state of a section does not hold? | It stops and reports: section 1 when the workflows still install a cli of the core 2 line, section 2 when web_app 1.1.0 is not published or the consumer check fails | agent |
| Which titles and types do the two sections carry? | feat(web_app): build on core 1.2.0, and feat(deps): build the modules on core 1.2.0 | agent |
| In which section does each text change? | The header comment of web_app in section 1; every other text in section 2, where the last module moves; section 2 changes no file under web_app | agent |
| Where does the rule for a later move of core across a major land? | In references/branches-and-versioning.md: the core line that the fleet builds on, and the order of a move across a major (the import line first, then the pins), with the warning that the pin task alone leaves two core majors | rule |

### Which commands move the pins of a module across the core major?

> In the module folder, after the import line is changed: cue mod get with the two versions, then cue mod tidy; never a hand edit of the module file, and never the pin task of the workspace

**Why:** The reference of the repo says that a bump across a major is cue mod get of the new major and then cue mod tidy in each module, and that this is the same pin writer that the workspace task wraps. The trial showed that the workspace task alone, with the import line untouched, leaves both core majors in the module file.

---

### Is the render comparison a file of the repo?

> No: its commands stand in the design, and the script that ran them in the trial stands in the evidence of the change

**Why:** The comparison is a check of this move, before against after. After the move there is no before to compare with.

**Not chosen:**

- A script and a task of the repo: The road adds a render step to CI after the moves, as its own pull request; a second script for the same job would land first and then be replaced

---

### Which library versions change?

> In each module: opmodel.dev/core from v2.0.0-beta.4 at major 2 to v1.2.0 at major 1, and opmodel.dev/catalogs/opm at major 4 from v4.6.0 to v4.9.0; the pin of cue.dev/x/k8s.io stays

**Why:** These are the two pins that the move names. Both are modules of the org's own registry, which the library check does not read.

---

### What does the build do when the start state of a section does not hold?

> It stops and reports: section 1 when the workflows still install a cli of the core 2 line, section 2 when web_app 1.1.0 is not published or the consumer check fails

**Why:** Each section rests on something that another pull request or a release delivers. A section that goes on without it lands a module that CI or a consumer cannot take.

---

### Which titles and types do the two sections carry?

> feat(web_app): build on core 1.2.0, and feat(deps): build the modules on core 1.2.0

**Why:** Only feat makes the release tool propose a minor in this repo. The guide scopes a commit to its module folder; a commit over ten folders takes the scope deps, as the last fleet-wide pin move did. Each title is the title of its pull request, because the repo squashes to the pull request title.

**Not chosen:**

- fix(deps) for both: fix cuts a patch, and the owner decided a minor for each module

---

### In which section does each text change?

> The header comment of web_app in section 1; every other text in section 2, where the last module moves; section 2 changes no file under web_app

**Why:** A feat commit bumps every module whose folder it touches, so a text edit under web_app in section 2 would cut a second release of web_app. The texts of the repo are true again when the last module has moved.

**Not chosen:**

- Every text in section 1: The guide would say that the fleet builds on core major 1 while ten modules still build on core major 2

---

### Where does the rule for a later move of core across a major land?

> In references/branches-and-versioning.md: the core line that the fleet builds on, and the order of a move across a major (the import line first, then the pins), with the warning that the pin task alone leaves two core majors

**Why:** The config says that a decision a later author needs lands in a reference file before the change is archived, and that the design declares it under Durable decisions. That reference holds the pin rules and the section on the core line, which the move makes false.

## Slices and tests

| Decision | Decided | By |
| --- | --- | --- |
| How is the change cut into slices? | Two slices, one for each section: S1 moves web_app alone and crosses every layer (the import line, the pins, the check command, the render comparison, the publish gates); S2 starts with the consumer check from the registry, moves the other ten modules the same way, corrects the texts and lands the rule for a later move | agent |

### How is the change cut into slices?

> Two slices, one for each section: S1 moves web_app alone and crosses every layer (the import line, the pins, the check command, the render comparison, the publish gates); S2 starts with the consumer check from the registry, moves the other ten modules the same way, corrects the texts and lands the rule for a later move

**Why:** The owner decided the two steps: web_app alone, then the other ten in one pull request. The repo gives one commit to a section, and the tracer bullet is the smallest module.

**Not chosen:**

- Three slices, with the texts and the rule in a slice of their own: A slice is a section and a section is a pull request here; a third one would be a pull request of text between two releases, and a docs commit under the module folders beside it gains nothing
