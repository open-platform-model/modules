## 1. linstor/

- [x] 1.1 Scaffold `linstor/` (`cue.mod`, `identity`) at `opmodel.dev/modules/linstor@v1`
- [x] 1.2 Vendor the four CRDs from piraeus-operator v2.10.7 into `crds/` and `crds_data.cue`
- [x] 1.3 Write `module.cue` and `components.cue`
- [x] 1.4 Write `README.md` and `DEPLOYMENT_NOTES.md`
- [x] 1.5 Register the module in `release-please-config.json` and `.release-please-manifest.json`
- [x] 1.6 Render with `debugValues` and with empty values, compare StorageClasses with the v0 render and the CRD specs with upstream
- [x] 1.7 `task check` green
- [x] 1.8 `opm module publish ./linstor --dry-run` green
- [x] 1.9 `openspec validate add-linstor-module --strict` green

## 2. Durable decisions

- [x] 2.1 Land the exact-name, scope and cutover decisions in `linstor/DEPLOYMENT_NOTES.md`
- [x] 2.2 Land the `#Objects` and vendored-CRD patterns in `DESIGN_PATTERNS.md` (sections 14, 15)
- [x] 2.3 `task check` green; `opm module publish ./linstor --dry-run` green
