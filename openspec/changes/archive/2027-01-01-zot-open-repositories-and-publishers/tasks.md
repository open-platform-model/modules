## 1. zot/

- [x] 1.1 Add `anonymousRepositories` and `publishers` to `#config` and to `debugValues`
- [x] 1.2 Render the rights from them, with the output of 1.0.0 when neither is set
- [x] 1.3 Bring the README up to date: the example, who may do what, the two fields, the limits
- [x] 1.4 Try it with the real registry: each kind of caller, each action, open and closed repositories, short patterns
- [x] 1.5 Add `requestTimeout`, and try it with an image that takes longer than 60 seconds each way
- [x] 1.6 `task check` and `opm module publish ./zot --dry-run` green

## 2. Durable decisions

- [x] 2.1 Land how `publishers` is set in a registry that runs, and what the refusals mean, in `zot/DEPLOYMENT_NOTES.md`
- [x] 2.2 `task check` and `opm module publish ./zot --dry-run` green
