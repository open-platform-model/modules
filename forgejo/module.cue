package forgejo

import (
	m "opmodel.dev/core@v1"

	id "opmodel.dev/modules/forgejo/identity"
)

m.#Module

metadata: {
	name:        "forgejo"
	modulePath:  id.ModulePath
	version:     id.Version
	description: "Forgejo - self-hosted git forge on one volume"
}

#config: {...}

debugValues: {}
