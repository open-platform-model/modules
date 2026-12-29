## 1. rustfs/

- [ ] 1.1 Scaffold `rustfs/` with `opm mod init opmodel.dev/modules/rustfs@v1`
- [ ] 1.2 Write `module.cue`: `#config` with the defaults and the required disk, and `debugValues`
- [ ] 1.3 Write `components.cue`: the workload with one volume at `/data`, the login as files, the two ports, the probes and the rights
- [ ] 1.4 Write `README.md`: what the disk needs, the Secret and the command that makes it, every field, both routes, a key for one bucket, a bucket with a lock, the labels and names that others may rely on
- [ ] 1.5 Register the module in `release-please-config.json` and `.release-please-manifest.json` at `1.0.0`
- [ ] 1.6 Try it on a cluster with the controller, a gateway with TLS and the namespace level `restricted`: install, a backup with a file of several GB and its restore, a key for one bucket, a lock, a missing Secret and a missing key, a new pod, a deleted instance that comes back with its data
- [ ] 1.7 `task check` and `opm module publish ./rustfs --dry-run` green

## 2. Durable decisions

- [ ] 2.1 Land the names and the path that never change, what the disk needs, how to grow it, how to update, and how to read the data without a cluster in `rustfs/DEPLOYMENT_NOTES.md`
- [ ] 2.2 `task check` green
