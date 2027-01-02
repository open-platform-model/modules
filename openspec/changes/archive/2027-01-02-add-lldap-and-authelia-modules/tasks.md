## 1. lldap/

- [x] 1.1 Scaffold `lldap/` with `opm mod init opmodel.dev/modules/lldap@v1`
- [x] 1.2 Write `module.cue`: `#config` and `debugValues`
- [x] 1.3 Write `components.cue`: the workload with one volume, the Secret as files, `setup` with the checks, the groups and the programs, Service and HTTPRoute
- [x] 1.4 Write `README.md`: how it is installed, the Secret and the commands that make it, every field, the first person, the names that others may rely on
- [x] 1.5 Register the module in `release-please-config.json` and `.release-please-manifest.json` at `1.0.0`
- [x] 1.6 Try it on a cluster with the controller: install, a group that is there already, a program, a new password in the Secret, a missing and an empty key, a restored database, the namespace level `restricted`
- [x] 1.7 Land the names that never change, the order of the pod, and what to save and how to put it back in `lldap/DEPLOYMENT_NOTES.md`
- [x] 1.8 `task check` and `opm module publish ./lldap --dry-run` green

## 2. authelia/

- [x] 2.1 Scaffold `authelia/` with `opm mod init opmodel.dev/modules/authelia@v1`
- [x] 2.2 Write `module.cue`: `#config` with the defaults and the refused settings, and `debugValues`
- [x] 2.3 Write `components.cue`: the workload with one volume, the settings in a ConfigMap, the Secret as files, `setup`, Service and HTTPRoute
- [x] 2.4 Write `README.md`: how it is installed, the Secret and the commands that make it, every field, how a service is connected, the names that others may rely on
- [x] 2.5 Register the module in `release-please-config.json` and `.release-please-manifest.json` at `1.0.0`
- [x] 2.6 Try it on a cluster with the controller: a service signs in with and without the group, with and without a second factor, mail and reset, a missing and an empty key, a restored database, the namespace level `restricted`
- [x] 2.7 Land the names that never change, the order of the pod, and what to save and how to put it back in `authelia/DEPLOYMENT_NOTES.md`
- [x] 2.8 `task check` and `opm module publish ./authelia --dry-run` green
