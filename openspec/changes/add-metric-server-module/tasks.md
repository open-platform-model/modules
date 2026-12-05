## 1. metric_server/

- [x] 1.1 Scaffold `metric_server/` (`cue.mod`, `identity`) at `opmodel.dev/modules/metric_server@v1`
- [x] 1.2 Write `module.cue` and `components.cue`
- [x] 1.3 Write `README.md` and `DEPLOYMENT_NOTES.md`
- [x] 1.4 Register the module in `release-please-config.json` and `.release-please-manifest.json`
- [x] 1.5 Render the module with `debugValues` and with default values, compare with the v0 render
- [x] 1.6 `task check` green
- [x] 1.7 `opm module publish ./metric_server --dry-run` green

## 2. Durable decisions

- [x] 2.1 Land the exact-name, `#ctx` slot and `#Objects` decisions in `metric_server/DEPLOYMENT_NOTES.md`
