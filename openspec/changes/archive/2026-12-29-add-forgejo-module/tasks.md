## 1. forgejo/

- [x] 1.1 Scaffold `forgejo/` with `opm mod init opmodel.dev/modules/forgejo@v1`
- [x] 1.2 Write `module.cue`: `#config` with the defaults and the refused settings, and `debugValues`
- [x] 1.3 Write `components.cue`: the workload with one volume, the Secret as files, the config in memory, the two init containers, Service and HTTPRoute
- [x] 1.4 Write `README.md`: how it is installed, the Secret and the commands that make it, every field, what is closed by default, the labels and names that others may rely on
- [x] 1.5 Register the module in `release-please-config.json` and `.release-please-manifest.json` at `1.0.0`
- [x] 1.6 Try it on a cluster with the controller: install, first login, push over HTTPS and SSH, a new pod, an update from an older Forgejo, a missing key, a failing script, a restored database, the namespace level `restricted`
- [x] 1.7 `task check` and `opm module publish ./forgejo --dry-run` green

## 2. Durable decisions

- [x] 2.1 Land the names that never change, the order of the pod, the place of the config file, what to save and how to put it back, and how to grow the volume in `forgejo/DEPLOYMENT_NOTES.md`
- [x] 2.2 Land the two authoring rules in `DESIGN_PATTERNS.md`
- [x] 2.3 `task check` green
