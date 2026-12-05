## 1. seafile/

- [x] 1.1 Scaffold `seafile/` (`cue.mod`, `identity`) at `opmodel.dev/modules/seafile@v1`
- [x] 1.2 Write `module.cue` and `components.cue`
- [x] 1.3 Write `README.md` and `DEPLOYMENT_NOTES.md`
- [x] 1.4 Register the module in `release-please-config.json` and `.release-please-manifest.json`
- [x] 1.5 Render with `debugValues`, with release-equivalent values and with an empty values file; compare with the v0 render object by object
- [x] 1.6 `task check` green
- [x] 1.7 `opm module publish ./seafile --dry-run` green
- [x] 1.8 `openspec validate add-seafile-module --strict` green

## 2. Durable decisions

- [x] 2.1 Land the instance-name, env Secret, update strategy, storage and handover decisions in `seafile/DEPLOYMENT_NOTES.md`
