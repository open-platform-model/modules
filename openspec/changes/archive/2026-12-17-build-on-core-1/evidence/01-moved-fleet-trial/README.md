# The trial of the move, on a scratch copy of the fleet

Run on 2026-12-17 on the tree of commit `b9c0de3` (`main`). Everything ran on scratch copies
outside the checkout. Nothing was published, no registry was started and no cluster was read.

- `cue` v0.17.1.
- The opm CLI, released builds with checked sums: `v1.0.0-beta.14` (the last on core major 2),
  `v1.0.0-beta.17` (on core major 1) and `v1.0.0-beta.10` (the build that the workflows install
  on `b9c0de3`).
- Registry, read only: `opmodel.dev=ghcr.io/open-platform-model,registry.cue.works`, as
  `CUE_REGISTRY` and as `OPM_REGISTRY`.
- The cli ran with `env -u OPM_CONFIG -u KUBECONFIG` and a scratch `HOME`.

## 1. The move of every module (`trial.sh`)

`trial.sh` copies each module, renders the copy as it is with beta.14, then moves a second copy
with the planned commands and renders it with beta.17:

```sh
# in the module folder; the import line of module.cue first
cue mod get opmodel.dev/core@v1.2.0 opmodel.dev/catalogs/opm@v4.9.0
cue mod tidy
cue vet ./...
cue fmt --check ./...
opm module vet .
opm module build . -o yaml
```

Its output:

| Module | Files that differ | get | tidy | cue vet | fmt check | opm vet | build | Objects | Output |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| apprise | cue.mod/module.cue module.cue | 0 | 0 | 0 | 0 | 0 | 0 | 3 | equal (7f41ac1e230f4421) |
| cert_manager | cue.mod/module.cue module.cue | 0 | 0 | 0 | 0 | 0 | 0 | 42 | equal (09dc9bcaabebd034) |
| gotify | cue.mod/module.cue module.cue | 0 | 0 | 0 | 0 | 0 | 0 | 4 | equal (206b24cdf95122b3) |
| istio_ambient | cue.mod/module.cue module.cue | 0 | 0 | 0 | 0 | 0 | 0 | 45 | equal (4b9fa2dfff63d8cb) |
| k8up | cue.mod/module.cue module.cue | 0 | 0 | 0 | 0 | 0 | 0 | 20 | equal (d05a4f5207a13d5a) |
| linstor | cue.mod/module.cue module.cue | 0 | 0 | 0 | 0 | 0 | 0 | 6 | equal (5e7d9cc41d9759c4) |
| metallb | cue.mod/module.cue module.cue | 0 | 0 | 0 | 0 | 0 | 0 | 24 | equal (36c3b8ed66f38f69) |
| metric_server | cue.mod/module.cue module.cue | 0 | 0 | 0 | 0 | 0 | 0 | 9 | equal (e9fa12736d893812) |
| ntfy | cue.mod/module.cue module.cue | 0 | 0 | 0 | 0 | 0 | 0 | 5 | equal (b992a5fa0fba9fcd) |
| seafile | cue.mod/module.cue module.cue | 0 | 0 | 0 | 0 | 0 | 0 | 9 | equal (13d68e7630ce0412) |
| web_app | cue.mod/module.cue module.cue | 0 | 0 | 0 | 0 | 0 | 0 | 2 | equal (e0e67ba8cbffbb90) |

The numbers are exit statuses. The last column holds the first 16 characters of the sha256 of the
rendered output, which is the same before and after.

The diff of the move, here for `web_app`; every module has the same two hunks, and `module.cue`
changes in one line:

```diff
 deps: {
 	"opmodel.dev/catalogs/opm@v4": {
-		v: "v4.6.0"
+		v: "v4.9.0"
 	}
-	"opmodel.dev/core@v2": {
-		v: "v2.0.0-beta.4"
+	"opmodel.dev/core@v1": {
+		v: "v1.2.0"
 	}
 }
```

```diff
-	m "opmodel.dev/core@v2"
+	m "opmodel.dev/core@v1"
```

`cue mod tidy` drops the entry of core at major 2 by itself. A module that pins
`cue.dev/x/k8s.io@v0` keeps that entry unchanged (seen in `metallb`).

## 2. The render comparison as a section runs it (`compare.sh`)

`compare.sh` takes the tree at the base commit and the moved tree, and compares the two renders
of each named module. Run on the base tree (`git archive` of `b9c0de3`) and the moved copies
of step 1:

| Module | Objects | Output | sha256, first 16 |
| --- | --- | --- | --- |
| apprise | 3 | equal | 7f41ac1e230f4421 |
| cert_manager | 42 | equal | 09dc9bcaabebd034 |
| gotify | 4 | equal | 206b24cdf95122b3 |
| istio_ambient | 45 | equal | 4b9fa2dfff63d8cb |
| istio_ambient.values-full | 60 | equal | b3495709c3963c0e |
| k8up | 20 | equal | d05a4f5207a13d5a |
| linstor | 6 | equal | 5e7d9cc41d9759c4 |
| metallb | 24 | equal | 36c3b8ed66f38f69 |
| metric_server | 9 | equal | e9fa12736d893812 |
| ntfy | 5 | equal | b992a5fa0fba9fcd |
| seafile | 9 | equal | 13d68e7630ce0412 |
| web_app | 2 | equal | e0e67ba8cbffbb90 |

Exit 0. The script catches a change: with `replicas` of the debug values of the moved `web_app`
set from 1 to 2, it prints `DIFFERS` for `web_app` and exits 1.

## 3. The check command on a tree with one moved module

A throwaway clone of `b9c0de3` with only `web_app` moved, which is the state of `main`
between the two sections: `task check:commit` exits 0. It vets each module by itself, so a
tree with both core majors passes.

## 4. The two steps of the release workflow on the moved `web_app`

In the same throwaway clone:

| Step | cli | Result |
| --- | --- | --- |
| `opm module publish --dry-run ./web_app` at the committed version 1.0.6 | beta.17 | exit 2, one refusal: the registry already holds `v1.0.6`. CI accepts exactly this |
| `opm module version set 1.1.0 ./web_app` | beta.17 | exit 0, `Set module version 1.0.6 -> 1.1.0 (identity/identity.cue)`, one changed line |
| `opm module publish --dry-run ./web_app` at 1.1.0 | beta.17 | exit 0, `kernel loader accepted`, `GO — pushing opmodel.dev/modules/web_app:v1.1.0` |
| the same | beta.10 | exit 0, the same `GO` line |

The dry run pushes nothing.

## 5. A cli of the core 2 line on the moved module

`opm module vet .` with beta.14 in the moved `web_app`: exit 2, `import failed`, with the
position of the instance that the cli makes and no cause. This is the cost that the road
accepts for a minor.

## 6. A render by module path equals the local render

`opm module build opmodel.dev/modules/web_app --version v1 -o yaml` with beta.14 fetches the
published 1.0.6 and prints the same bytes as the local render of the base tree (sha256
`e0e67ba8cbffbb90`, first 16). So a render of a published module by its path can be held
against the last column of the table in step 1.

## What this does not show

- A real publish of a moved module, and the versions that the release tool proposes.
- What the released cli resolves from the registry after `web_app` 1.1.0 exists.
- A moved module in a cluster, under the controller.
- Other values than the debug values of each module and the fuller values file of
  `istio_ambient`.
