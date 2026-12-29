// Package rustfs defines the RustFS module: an S3 object store.
//
// - module.cue:     metadata and config schema
// - components.cue: the one component, `rustfs`
package rustfs

import (
	id "opmodel.dev/modules/rustfs/identity"
	m "opmodel.dev/core@v1"
)

m.#Module

metadata: {
	name:        "rustfs"
	modulePath:  id.ModulePath
	version:     id.Version
	description: "RustFS - S3 object store with a web page, on one volume"
}

// Open until the fields are written: any value passes, and nothing is rendered from it.
#config: {...}

debugValues: {}
