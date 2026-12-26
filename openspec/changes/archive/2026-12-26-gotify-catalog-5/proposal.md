## Why

Catalog 5.0.0 gives each copy of a stateful workload its own disk. `gotify` is the first
module of this repo on catalog 5, and the example for the next ones.

## What Changes

- `gotify/`, `feat!:`. **BREAKING**: the module moves to `opmodel.dev/catalogs/opm@v5` 5.0.0 and
  to the path major `opmodel.dev/modules/gotify@v4`, version 4.0.0. It obeys the cross-train
  major separation rule: the `v1` train publishes this path at `@v1`.
- Root documents say that `main` holds modules of both catalog majors, and how a module moves.

## Before / After

No `#config` field changes. **Before**

```cue
import bp "opmodel.dev/catalogs/opm/blueprints/v1beta1"
// renders: a PersistentVolumeClaim <instance>-gotify-data, and a pod volume that names it
```

**After**

```cue
import bp "opmodel.dev/catalogs/opm/blueprints/v1beta2"
// renders: a StatefulSet claim template "data"; Kubernetes creates data-<instance>-gotify-0
```

## Catalog contract

`opmodel.dev/core@v1` 1.2.0 (no change) and `opmodel.dev/catalogs/opm@v5` 5.0.0. No new catalog
member. The move across the major is `cue mod` in the module.

## Impact

One module directory. An operator needs a Platform that serves catalog 5, the `opm` CLI and the
controller 1.5.0, and moves the disk of each instance that has `storage.data.type: "pvc"`.

## User stories

- As an operator, I want the steps before the upgrade, so that gotify keeps its data.
- As a module author, I want one tested recipe, so that I can move the next module.

## Enhancement

None.
