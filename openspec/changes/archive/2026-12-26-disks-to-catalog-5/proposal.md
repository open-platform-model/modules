## Why

`gotify` moved to catalog 5 and held on a cluster. `ntfy` and `seafile` are the other modules of
this repo with a disk.

## What Changes

- `ntfy/`, `feat!:`. **BREAKING**: catalog 5.0.0, path major `@v4`, version 4.0.0.
- `seafile/`, `feat!:`. **BREAKING**: catalog 5.0.0, path major `@v3`, version 3.0.0.

Both obey the cross-train major separation rule. No setting and no default changes.

## Before / After

**Before**

```cue
import bp "opmodel.dev/catalogs/opm/blueprints/v1beta1"
// claims <instance>-<component>-<volume>, mounted by the StatefulSet
```

**After**

```cue
import bp "opmodel.dev/catalogs/opm/blueprints/v1beta2"
// claim templates; claims <volume>-<instance>-<component>-0
```

## Catalog contract

`opmodel.dev/core@v1` 1.2.0 (no change) and `opmodel.dev/catalogs/opm@v5` 5.0.0.

## Impact

Two module directories, each with its own major. An operator needs a Platform that serves catalog
5, the `opm` CLI and the controller 1.5.0, and moves each disk.

## User stories

- As an operator, I want the claim names of my module, so that I can move its disks.

## Enhancement

None.
