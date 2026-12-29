## 1. zot/

Seam: the rendered objects of the module, and the registry as its clients reach it.

- [x] 1.1 Scaffold `zot/` with `opm mod init opmodel.dev/modules/zot@v1`
- [x] 1.2 Write `module.cue`: `#config` with the defaults and the required disk, and `debugValues`
- [x] 1.3 Write `components.cue`: the workload with one volume, zot's settings, the users as a file, the port, the probes and the rights
- [x] 1.4 Write `README.md`: the Secret and the command that makes it, every field, the route, the names that others may rely on
- [x] 1.5 Register the module in `release-please-config.json` and `.release-please-manifest.json` at `1.0.0`
- [ ] 1.6 Try it on a cluster with the controller and the namespace level `restricted`: install, publish and fetch with and without a login, deleting, a missing Secret, a changed password, a new pod, a deleted instance that comes back with its data
- [ ] 1.7 `task check` and `opm module publish ./zot --dry-run` green

## 2. Durable decisions

Seam: none, text only.

- [x] 2.1 Land the names and the path that never change, how to grow the disk and how to change a password in `zot/DEPLOYMENT_NOTES.md`
- [ ] 2.2 `task check` and `opm module publish ./zot --dry-run` green
