## Why

The seafile module takes `adminPassword` and `dbRootPassword` as plain strings and renders two
Secrets from them. An operator who applies an instance with a tool that stores the instance
values in a cluster object then stores both passwords in that object, next to the rendered
Secrets. The module can avoid this: the two containers can read Secrets that already exist,
and `#config` can carry only the Secret names.

## What Changes

**`seafile/` (release class `feat!:`):**

- Remove `adminPassword` and `dbRootPassword` from `#config`.
- Add `secretNames?: {seafileEnv?, mariadbEnv?}`. A slot names an existing Secret. With no
  value, the name is `<instance>-seafile-env` and `<instance>-mariadb-env`, the names version 1
  rendered.
- Render no Secret. The `seafile` and `mariadb` containers keep their `envFrom` references, so
  both pod templates are unchanged apart from the name an override sets.
- `debugValues` holds the two Secret names and no password.
- README and `DEPLOYMENT_NOTES.md` list each Secret (slot, default name, keys, reader), give the
  rotation order and describe the move from version 1.
- `DESIGN_PATTERNS.md` gains "Secrets by reference", because the interim rule there said no
  module references a pre-existing Secret.

**Path major moves, v1 to v2.** `opmodel.dev/modules/seafile` goes to major v2: a removed
`#config` field is a new version major and so a new path major. The cross-train major separation
rule holds: the legacy train publishes this path at v0, and the `v1` branch has no `seafile`
directory. The change edits `cue.mod/module.cue` and `ModulePath` in `identity/identity.cue` by
hand, as the fleet did for the earlier crossings, and sets `Version` to `2.0.0` with
`opm module version set`. The version and the path must agree before `task vet` and the publish
gates accept the tree. The manifest stays at `1.0.0`, because only release-please writes it.

**Breaking, with the operator's cost:**

- An instance that sets `adminPassword` or `dbRootPassword` fails to build: the fields are gone.
- The two Secrets must exist before the apply. A pod does not start without its Secret.
- An instance applied with version 1 holds both Secrets in its inventory. The first apply of
  version 2 prunes them. The migration in `DEPLOYMENT_NOTES.md` creates Secrets under other names
  first and sets `secretNames`.
- The import path changes to `opmodel.dev/modules/seafile@v2`, and the `module.opmodel.dev/uuid`
  label changes, because it derives from the path.

## Before / After

**Before**

```cue
// seafile/module.cue
#config: {
	adminPassword!:  string & !=""
	dbRootPassword!: string & !=""
	...
}

// seafile/components.cue
seafile: {bp.#StatefulWorkload, res.#Secrets, tr.#Expose, ...}
mariadb: {bp.#StatefulWorkload, res.#Secrets, tr.#Expose, ...}
// spec: secrets: env: data: {DB_ROOT_PASSWD: #config.dbRootPassword, ...}
```

**After**

```cue
// seafile/module.cue
#config: {
	secretNames?: {
		seafileEnv?: string & strings.MaxRunes(253) & =~"^[a-z0-9]([-a-z0-9.]*[a-z0-9])?$"
		mariadbEnv?: string & strings.MaxRunes(253) & =~"^[a-z0-9]([-a-z0-9.]*[a-z0-9])?$"
	}
	...
}

// seafile/components.cue
seafile: {
	bp.#StatefulWorkload, tr.#Expose, ...
	_envSecretName: string | *"\(#ctx.instance.name)-seafile-env"
	if #config.secretNames != _|_ if #config.secretNames.seafileEnv != _|_ {
		_envSecretName: #config.secretNames.seafileEnv
	}
	// container: envFrom: [{secretRef: name: _envSecretName}]
}
// mariadb: the same with mariadbEnv and "<instance>-mariadb-env"
```

Rendered objects for an instance `seafile`: 9 objects, down from 11. The Secrets `seafile-seafile-env`
and `seafile-mariadb-env` are gone. Every other object, including all three pod templates,
renders as before for the same values and default Secret names.

## Catalog contract

Requires `opmodel.dev/core@v2` v2.0.0-beta.4 and `opmodel.dev/catalogs/opm@v4` v4.6.0, the pins
the module already carries. No `task deps:update` is needed. The module uses no catalog member it
did not use before and drops `#Secrets` (resource) from both components.

## Impact

- `seafile/`: `feat!:`. The path major moves from v1 to v2; the proposal names it, as
  the constitution requires.
- Principle V: `secretNames` is the one added field. Without it the Secret names could not
  follow an operator's naming, and an operator with existing Secrets could not use the module.
- No other module changes. The active change `add-seafile-module` describes version 1 and is
  left as written.

## Enhancement

None.
