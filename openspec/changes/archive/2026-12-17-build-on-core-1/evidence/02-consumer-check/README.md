# The consumer check on the published web_app 1.1.0

Run on 2026-12-17, after `web_app` 1.1.0 was published and before any other module moved.
Everything ran in a new scratch folder that is inside no CUE module, with a new scratch home,
without `OPM_CONFIG` and `KUBECONFIG`. Nothing was published and no cluster was read.

- The opm CLI `v1.0.0-beta.17` (released build, sum checked; the build that the workflows
  install) for the four commands.
- The opm CLI `v1.0.0-beta.14` (the last on core major 2; released build, sum checked) for the
  render of the 1.0.6 release, with its own new scratch home.
- `cue` v0.17.1.
- Registry, read only: `opmodel.dev=ghcr.io/open-platform-model,registry.cue.works`, as
  `CUE_REGISTRY` and as `OPM_REGISTRY`.

## The four commands

| # | Command | Exit | Key line |
| --- | --- | --- | --- |
| 1 | `opm module build opmodel.dev/modules/web_app -o yaml` | 0 | `Resolved opmodel.dev/modules/web_app -> v1 1.1.0 (highest major on core v1)`; 2 objects, `Deployment` and `Service` |
| 2 | `opm instance init web opmodel.dev/modules/web_app -n demo` | 0 | `Resolved opmodel.dev/modules/web_app -> v1 1.1.0 (highest major on core v1)`; `Initialized instance web/` with `cue.mod/module.cue`, `instance.cue`, `values.cue` |
| 3 | `opm instance vet web/instance.cue --offline` | 0 | `Instance valid (2 resources)`: `Deployment/demo/web-web` and `Service/demo/web-web` |
| 4 | `opm instance build web --offline -o yaml` | 0 | two objects: a `Service` and a `Deployment` |

The CLI reports `web_app` at 1.1.0 and took it with no version named.

## The package that the second command wrote

`web/cue.mod/module.cue` holds these pins in `deps`, and no core at major 2:

```cue
"opmodel.dev/catalogs/opm@v4": {
	v: "v4.9.0"
}
"opmodel.dev/core@v1": {
	v: "v1.2.0"
}
"opmodel.dev/modules/web_app@v1": {
	v: "v1.1.0"
}
```

`web/instance.cue` imports `core "opmodel.dev/core@v1"` and
`opmModule "opmodel.dev/modules/web_app@v1"`, and embeds `core.#ModuleInstance`.

## The comparison with the 1.0.6 release

`opm module build opmodel.dev/modules/web_app --version 1.0.6 -o yaml` with beta.14 exits 0 and
reports `Resolved opmodel.dev/modules/web_app -> v1 1.0.6 (pinned)`. Each output holds two lines
of the label `module.opmodel.dev/version`. With those lines left out of both, each output has
71 lines and the two are byte-equal (sha256, first 16 characters: `bd7d7873e6999489` for both).

## Result

Every condition of the check holds: four exits of 0, the CLI at 1.1.0, the pins and the import
as above, and two objects in the last command, a Deployment and a Service. The check passes.

## What this does not show

- A module other than `web_app`. The other ten are not published on core major 1 yet.
- A cluster, or the controller.
- A CLI of the core 2 line against 1.1.0: the trial in `evidence/01-moved-fleet-trial/README.md`
  shows that it stops with `import failed`.
- Values other than the debug values of `web_app`.
