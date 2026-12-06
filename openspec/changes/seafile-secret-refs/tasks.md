## 1. seafile/

- [x] 1.1 Remove `adminPassword` and `dbRootPassword`, add `secretNames`, drop the rendered Secrets and the `#Secrets` resource
- [x] 1.2 Move the path major to v2 and set `Version` to `2.0.0` with `opm module version set`
- [x] 1.3 Rewrite `README.md` and `DEPLOYMENT_NOTES.md` for Secrets by reference and the move from version 1
- [x] 1.4 Render version 1 and this tree with the same values and compare object by object
- [x] 1.5 `task check` and `opm module publish ./seafile --dry-run` green

## 2. Durable decisions

- [x] 2.1 Add "Secrets by reference" to `DESIGN_PATTERNS.md` and the Secret table to `seafile/DEPLOYMENT_NOTES.md`
- [x] 2.2 `task check` green
