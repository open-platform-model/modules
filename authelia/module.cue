package authelia

import (
	m "opmodel.dev/core@v1"

	id "opmodel.dev/modules/authelia/identity"
)

m.#Module

metadata: {
	name:        "authelia"
	modulePath:  id.ModulePath
	version:     id.Version
	description: "Authelia - login page for all services, with its data on one volume"
}

#config: {...}

debugValues: {}
