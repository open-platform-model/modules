// Package rustfs defines the RustFS module: an S3 object store.
//
// - module.cue:     metadata and config schema
// - components.cue: the one component, `rustfs`
//
// One pod with one volume. No password passes through the module: the admin
// login comes from a Secret that exists before the apply. Buckets, users and
// their keys are made in the store itself, on its page or with an S3 client.
//
// Upstream: https://rustfs.com
package rustfs

import (
	"strings"
	id "opmodel.dev/modules/rustfs/identity"
	m "opmodel.dev/core@v1"
	res "opmodel.dev/catalogs/opm/resources/v1beta2"
)

m.#Module

metadata: {
	name:        "rustfs"
	modulePath:  id.ModulePath
	version:     id.Version
	description: "RustFS - S3 object store with a web page, on one volume"
}

#config: {
	// RustFS's own image. The module relies on its user id, its start script and
	// its paths. A newer RustFS may change the data, and an older one may not
	// read them afterwards. The digest decides over the tag: give both.
	image: res.#Image & {
		repository: string | *"rustfs/rustfs"
		tag:        string | *"1.1.0"
		digest:     string | *"sha256:2b7ab5b97481d4670de29826b09999ec809ad94e1825cec39642023477742620"
	}

	// Names of Secrets that exist before the apply. `admin` holds the admin login
	// under the keys `access-key` and `secret-key`, default `<instance>-rustfs-admin`.
	// While the Secret or a key is missing, the pod does not start, and neither
	// with `rustfsadmin` as the secret key, which RustFS has from the factory.
	secretNames?: admin?: string & strings.MaxRunes(253) & =~#"^[a-z0-9]([-a-z0-9]*[a-z0-9])?(\.[a-z0-9]([-a-z0-9]*[a-z0-9])?)*$"#

	// The volume with everything that RustFS stores, its users and keys too. The
	// class must give a block device, best with XFS, and never NFS. Kubernetes
	// never changes the claim template: DEPLOYMENT_NOTES.md says how it grows.
	storage: data: {
		size!:         string & !=""
		storageClass!: string & !=""
	}

	// The region that the store names when a client asks.
	region: string & !="" | *"us-east-1"

	// The web page for buckets, users and keys, on a port of its own.
	console: enabled: bool | *true

	resources?: res.#ResourceRequirementsSchema
}

// debugValues exercises the full #config surface for local `cue vet`. It holds
// the name of a Secret and no secret value.
debugValues: {
	image: pullPolicy:  "IfNotPresent"
	secretNames: admin: "debug-rustfs-admin"
	storage: data: {
		size:         "10Gi"
		storageClass: "standard"
	}
	region: "us-east-1"
	console: enabled: true
	resources: {
		requests: {cpu: "100m", memory: "512Mi"}
		limits: {memory: "2Gi"}
	}
}
