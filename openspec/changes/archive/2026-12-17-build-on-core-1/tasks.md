## 1. web_app builds on core 1.2.0

- [x] 1.1 Check the start state: `OPM_CLI_VERSION` in `.github/workflows/ci.yml` and in `.github/workflows/release.yml` names an opm CLI of `v1.0.0-beta.15` or later. When it does not, stop and report: the pull request that moves the opm CLI of the workflows lands first
- [x] 1.2 `web_app/module.cue`: change the import line of core to `m "opmodel.dev/core@v1"`, and in the header comment change `core@v2 identity reshape` to `the core identity reshape`. Change no other line
- [x] 1.3 In `web_app/`, run `cue mod get opmodel.dev/core@v1.2.0 opmodel.dev/catalogs/opm@v4.9.0`, then `cue mod tidy`. The module file then holds `opmodel.dev/core@v1` at `v1.2.0`, the catalog at `v4.9.0`, no key of core at major 2, and no other changed line
- [x] 1.4 `opm module vet ./web_app` exits 0 with the opm CLI that the workflows install
- [x] 1.5 Run the render comparison of `design.md` for `web_app`, with the tree of the base commit of the section as the base tree. It prints `equal` with 2 objects and exits 0
- [x] 1.6 Show the Done when line: the text search of `design.md` prints no line under `web_app/`, and `git diff --name-only <base of the section>` lists `web_app/module.cue`, `web_app/cue.mod/module.cue` and the change folder, and no other path
- [x] 1.7 `task check` green; `opm module publish ./web_app --dry-run` has one refusal, the version that the registry already holds (commit type `feat(web_app)`)

## 2. The other ten modules build on core 1.2.0, and the texts say so

- [x] 2.1 Check the start state: section 1 is on `main`, and the registry holds `opmodel.dev/modules/web_app` at `v1.1.0`. When it does not, stop and report: the release of `web_app` 1.1.0 comes first
- [x] 2.2 Run the consumer check of `design.md` and write its record to `evidence/02-consumer-check/README.md` in the change folder. When a command fails or a condition does not hold, stop and report, and move no module
- [x] 2.3 `module.cue` of `apprise`, `cert_manager`, `gotify`, `istio_ambient`, `k8up`, `linstor`, `metallb`, `metric_server`, `ntfy` and `seafile`: change the import line of core to `m "opmodel.dev/core@v1"`
- [x] 2.4 In each of those ten folders, run `cue mod get opmodel.dev/core@v1.2.0 opmodel.dev/catalogs/opm@v4.9.0`, then `cue mod tidy`. Each module file then holds `opmodel.dev/core@v1` at `v1.2.0`, the catalog at `v4.9.0`, no key of core at major 2, and no other changed line
- [x] 2.5 The header comment of `module.cue` in `apprise`, `gotify` and `ntfy`, and `README.md` of `apprise`, `gotify`, `ntfy`, `istio_ambient`, `linstor`, `metallb`, `metric_server` and `seafile`: give each sentence the words of the table "The text of the modules" in `design.md`, and change no other sentence
- [x] 2.6 `AGENTS.md`, `README.md`, `GLOSSARY.md` and `openspec/config.yaml`: give each place the words of "The texts of the repo" in `design.md`. Leave the Mentions rule of `AGENTS.md` as it is
- [x] 2.7 `references/branches-and-versioning.md`: give the section on fleet versioning its new heading and words, search the repo for the old heading and correct each place that names it, and add to the section Pins the order of a move of core across a major, as "Durable decisions" in `design.md` gives it
- [x] 2.8 `opm module vet ./<name>` exits 0 for each of the ten modules with the opm CLI that the workflows install
- [x] 2.9 Run the render comparison of `design.md` for the ten modules, with the tree of the base commit of the section as the base tree. It prints `equal` for each module and for the fuller values of `istio_ambient`, and exits 0
- [x] 2.10 Show the Done when line: the text search of `design.md` prints one line, the Mentions rule of `AGENTS.md`; each of the ten module files holds exactly one key of `opmodel.dev/core`; `git diff --name-only <base of the section> -- web_app .github` prints nothing
- [x] 2.11 `task check` green; `opm module publish ./<name> --dry-run` for each of the ten modules has one refusal, the version that the registry already holds (commit type `feat(deps)`)
