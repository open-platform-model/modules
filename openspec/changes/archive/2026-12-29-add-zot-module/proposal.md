## Why

The fleet has no module for an OCI registry, so an End-user who wants to keep their own images, modules
or other artifacts at home or in a closed network writes the manifests by hand. zot is a registry in one
program with nothing around it. Two traps are worth closing once for everybody: without a list of users
anybody who reaches zot can write into it, and a list with an unusable password hash is taken without a word.

## What Changes

**New module directory `zot/` (release class `feat:`):**

- One stateful component `zot`: StatefulSet with one copy, one claim and a Service with the port `http` (5000).
- The minimal build of zot: a registry and nothing else, with no page, no search and no scanner.
- The users and their password hashes come from one Secret that exists before the apply. The module renders
  no Secret and takes no value of one. While the Secret or its key is missing, the pod does not start.
- Closed by default: nobody reads or writes without a login. `anonymousRead: true` opens reading.
- Every user of the Secret can read and publish. Deleting takes `allowDelete: true`.
- The pod fits the Pod Security level `restricted`, with a read-only root.
- Registered in `release-please-config.json` and `.release-please-manifest.json` at `1.0.0`.

Path major: the module publishes as `opmodel.dev/modules/zot@v1`. No other train publishes this path, so
the cross-train major separation rule holds.

**Not included:** different rights for different users or repositories, several servers, mirrors of other
registries, storage in S3, the page, a backup, and routes. See `design.md` for the routes.

## User stories

- As an End-user, I want a registry from a size, a storage class and one Secret, so that I write no manifests.
- As an End-user, I want nobody to publish without a password, so that what I fetch is what I published.
- As an End-user, I want to open reading to everybody who reaches the registry, so that devices fetch without a password.
- As an End-user, I want my artifacts to stay when I delete the instance, so that a mistake costs a new apply and not the data.

## Before / After

**Before**

none

**After**

```cue
// zot/module.cue
#config: {
	image: res.#Image & {
		repository: string | *"ghcr.io/project-zot/zot-minimal"
		tag:        string | *"v2.1.24"
		digest:     string | *"sha256:a28ce4b659c680e367de58595122805028b6d73b5487fb48c7219b46f6a82430"
	}
	secretNames?: users?: string // a DNS name, default <instance>-zot-users
	storage: data: {
		size!:         string & !=""
		storageClass!: string & !=""
	}
	anonymousRead: bool | *false
	allowDelete:   bool | *false
	resources?: res.#ResourceRequirementsSchema
}

// zot/components.cue
#components: zot: {
	bp.#StatefulWorkload, tr.#Expose, tr.#SecurityContext, tr.#WorkloadIdentity, res.#ConfigMaps
}
```

Rendered objects for an instance `images`: StatefulSet and Service `images-zot`, a ConfigMap with zot's
settings, and the claim `data-images-zot-0` from the claim template.

The Secret:

| Key | What it is |
| --- | --- |
| `htpasswd` | One line `<user>:<bcrypt hash>` for each user |

## Catalog contract

`opmodel.dev/core@v1` v1.2.0 and `opmodel.dev/catalogs/opm@v5` v5.0.0, as in the other modules on
catalog 5. No `task deps:update` is needed first, and no new catalog member. The module uses catalog
blueprints, resources and traits only.

## Impact

- `zot/`: new, `feat:`. No path major moves, and no other module directory is touched.
- The End-user needs the opm CLI and the controller 1.5.0 or later, a Platform that serves catalog 5
  and a storage class, and creates the Secret before the apply.

## Enhancement

None.
