package lldap

import (
	m "opmodel.dev/core@v1"

	id "opmodel.dev/modules/lldap/identity"
)

m.#Module

metadata: {
	name:        "lldap"
	modulePath:  id.ModulePath
	version:     id.Version
	description: "LLDAP - accounts and groups on one volume"
}

#config: {...}

debugValues: {}
