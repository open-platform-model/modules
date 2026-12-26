## Why

The fleet moves to catalog 5. Eight modules of this repo have no disk, so their rendered objects
do not need to change.

## What Changes

`apprise/`, `cert_manager/`, `istio_ambient/`, `k8up/`, `linstor/`, `metallb/`, `metric_server/`,
`web_app/`, each `feat:`: catalog 5.0.0 in place of 4.9.0, same path major. release-please sets the
version. Each README says what the cluster needs.

## Before / After

No `#config` and no component shape changes. **Before**

```cue
import bp "opmodel.dev/catalogs/opm/blueprints/v1beta1"
```

**After**

```cue
import bp "opmodel.dev/catalogs/opm/blueprints/v1beta2"
```

Rendered objects, from the step 4.9.0 to 4.11.0: `apprise` and `web_app` gain
`serviceAccount: ""`; the Secret of `metallb` carries the same value under `data` in place of
`stringData`. Catalog 5.0.0 adds nothing to these modules.

## Catalog contract

`opmodel.dev/core@v1` 1.2.0 (no change) and `opmodel.dev/catalogs/opm@v5` 5.0.0.

## Impact

Eight module directories. An operator with a `Platform` adds catalog 5 to it, and uses the
controller 1.5.0.

## User stories

- As an operator, I want to know what the cluster needs, so that the upgrade is not refused.

## Enhancement

None.
