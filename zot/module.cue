// Package zot defines the zot module: a registry for OCI images and artifacts.
//
// - module.cue:     metadata and config schema
// - components.cue: the one component, `zot`
//
// One pod with one volume. No password passes through the module: the users and
// the hashes of their passwords come from a Secret that exists before the apply.
//
// Upstream: https://zotregistry.dev
package zot

import (
	"strings"
	id "opmodel.dev/modules/zot/identity"
	m "opmodel.dev/core@v1"
	res "opmodel.dev/catalogs/opm/resources/v1beta2"
)

m.#Module

metadata: {
	name:        "zot"
	modulePath:  id.ModulePath
	version:     id.Version
	description: "zot - registry for OCI images and artifacts, on one volume"
}

#config: {
	// The minimal build of zot: the registry, without page, search and scanner.
	// With `webPage` the full build of the same version, because the minimal one
	// holds no page. The digest decides over the tag: give both.
	image: res.#Image & {
		tag: string | *"v2.1.24"
		if !webPage {
			repository: string | *"ghcr.io/project-zot/zot-minimal"
			digest:     string | *"sha256:a28ce4b659c680e367de58595122805028b6d73b5487fb48c7219b46f6a82430"
		}
		if webPage {
			repository: string | *"ghcr.io/project-zot/zot"
			digest:     string | *"sha256:d8e106547699efc16c0267d7ff29efd7b17d93ecfc8c3b4d76437c2a690d9030"
		}
	}

	// A web page on the same port, to look through the images and search them. It
	// shows each caller what they can fetch. A login on the page needs https, and
	// lasts two hours, also when the user is taken out meanwhile:
	// DEPLOYMENT_NOTES.md. The scan for weak spots stays off.
	webPage: bool | *false

	// Names of Secrets that exist before the apply. `users` holds the key
	// `htpasswd` with a line `<user>:<bcrypt hash>` for each user, default
	// `<instance>-zot-users`. While the Secret or the key is missing, the pod does
	// not start. A password that is no bcrypt hash lets nobody in.
	secretNames?: users?: string & strings.MaxRunes(253) & =~#"^[a-z0-9]([-a-z0-9]*[a-z0-9])?(\.[a-z0-9]([-a-z0-9]*[a-z0-9])?)*$"#

	// The volume with everything that is published. Kubernetes never changes the
	// claim template: DEPLOYMENT_NOTES.md says how it grows.
	storage: data: {
		size!:         string & !=""
		storageClass!: string & !=""
	}

	// Everybody who reaches the registry can list and fetch, without a login.
	// Publishing always takes one.
	anonymousRead: bool | *false

	// Repositories that everybody who reaches the registry can list and fetch,
	// without a login. All others stay as `anonymousRead` says. `*` stands for
	// anything inside one folder, `**` for folders too: "public/**".
	//
	// At least three characters, or "**". Of the patterns that fit, zot takes the
	// longest, and the closed one is "**": a pattern of one character would never
	// open anything, and one of two would do so only now and then. `**` stands
	// alone between two slashes, and no slash stands at either end: zot takes the
	// rest without a word and opens something else than it reads.
	anonymousRepositories?: [..."**" | strings.MinRunes(3) & =~#"^(\*\*?|(\*[._-]|\*?[a-z0-9])[a-z0-9._-]*(\*[a-z0-9._-]+)*\*?)(/(\*\*?|(\*[._-]|\*?[a-z0-9])[a-z0-9._-]*(\*[a-z0-9._-]+)*\*?))*$"#]

	// The users who can publish. All other users can only fetch. Without this
	// field every user can publish. A name that is not in the Secret has no effect.
	publishers?: [_#user, ..._#user]
	_#user: string & =~#"^[^:\s]+$"#

	// Whoever can publish can delete too. Without it a registry only grows.
	allowDelete: bool | *false

	// The time that one request may take, with all that it sends or fetches: "1h".
	// Without this field zot cuts it off after 60 seconds, in the middle of a
	// layer. Whoever holds a request open costs memory for so long.
	requestTimeout?: string & =~#"^[1-9][0-9]{0,3}[smh]$"#

	// Take zot's own databases away at every start of the pod. zot makes them anew from
	// the images, and does not start with a torn one, as a backup of a running
	// zot can hold. For a volume that is backed up. It costs some seconds at a
	// start, and the stars and counts of the web page.
	freshDatabases: bool | *false

	// Image of that step. It needs `rm`. The pod waits until it is there.
	initImage: res.#Image & {
		repository: string | *"busybox"
		tag:        string | *"1.37"
		digest:     string | *"sha256:5b0da975d434fb4475a57a353c505122dffbe8b066b7414a3a4391e20bc41028"
	}

	resources?: res.#ResourceRequirementsSchema
}

// debugValues exercises the full #config surface for local `cue vet`. It holds
// the name of a Secret and no secret value. With `anonymousRead` the open
// repositories have no effect of their own, and both are rendered.
debugValues: {
	image: pullPolicy:  "IfNotPresent"
	secretNames: users: "debug-zot-users"
	storage: data: {
		size:         "10Gi"
		storageClass: "standard"
	}
	anonymousRead: true
	anonymousRepositories: ["public/**"]
	publishers: ["publisher"]
	allowDelete:    true
	requestTimeout: "15m"
	webPage:        true
	freshDatabases: true
	initImage: pullPolicy: "IfNotPresent"
	resources: {
		requests: {cpu: "50m", memory: "64Mi"}
		limits: {memory: "512Mi"}
	}
}
