## Why

The fleet has no module for an S3 object store, so an End-user who needs one for backups or for an
app writes the manifests by hand. RustFS is a store in one program with a web page. It also has
traps that a module can close once for everybody: without a login it starts with the one from the
factory, its data must not lie on NFS, and it calls out to the internet at each start.

## What Changes

**New module directory `rustfs/` (release class `feat:`):**

- One stateful component `rustfs`: StatefulSet with one copy, one claim and a Service with the ports
  `s3` (9000) and `console` (9001).
- The admin login comes from one Secret that exists before the apply. The module renders no Secret
  and takes no value of one. While the Secret or a key in it is missing, the pod does not start, and
  neither with the password from the factory.
- The version check of RustFS, which asks `version.rustfs.com` at each start, is off.
- The pod fits the Pod Security level `restricted`, with a read-only root.
- Registered in `release-please-config.json` and `.release-please-manifest.json` at `1.0.0`.

Path major: the module publishes as `opmodel.dev/modules/rustfs@v1`. No other train publishes this
path, so the cross-train major separation rule holds.

**Not included:** several servers or disks, buckets and keys as values, a backup, and routes. See
`design.md` for the routes.

## User stories

- As an End-user, I want a store from a size, a storage class and one Secret, so that I write no manifests.
- As an End-user, I want the pod to stop when the login is missing, so that the store never opens with the one from the factory.
- As an End-user, I want my data to stay when I delete the instance, so that a mistake costs a new apply and not the data.
- As an End-user, I want a store that reports to nobody, so that I can run it in a closed network.

## Before / After

**Before**

none

**After**

```cue
// rustfs/module.cue
#config: {
	image: res.#Image & {
		repository: string | *"rustfs/rustfs"
		tag:        string | *"1.1.0"
		digest:     string | *"sha256:2b7ab5b97481d4670de29826b09999ec809ad94e1825cec39642023477742620"
	}
	secretNames?: admin?: string // a DNS name, default <instance>-rustfs-admin
	storage: data: {
		size!:         string & !=""
		storageClass!: string & !=""
	}
	region: string | *"us-east-1"
	console: enabled: bool | *true
	resources?: res.#ResourceRequirementsSchema
}

// rustfs/components.cue
#components: rustfs: {
	bp.#StatefulWorkload, tr.#Expose, tr.#SecurityContext, tr.#WorkloadIdentity
}
```

Rendered objects for an instance `store`: StatefulSet and Service `store-rustfs`, and the claim
`data-store-rustfs-0` from the claim template. With `console: enabled: false` the Service has the
port `s3` only.

The Secret:

| Key | What it is |
| --- | --- |
| `access-key` | The name of the admin login |
| `secret-key` | Its password |

## Catalog contract

`opmodel.dev/core@v1` v1.2.0 and `opmodel.dev/catalogs/opm@v5` v5.0.0, as in the other modules on
catalog 5. No `task deps:update` is needed first, and no new catalog member. The module uses catalog
blueprints and traits only.

## Impact

- `rustfs/`: new, `feat:`. No path major moves, and no other module directory is touched.
- The End-user needs the opm CLI and the controller 1.5.0 or later, a Platform that serves catalog 5
  and a storage class for block storage, and creates the Secret before the apply.

## Enhancement

None.
