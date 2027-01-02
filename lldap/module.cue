// Package lldap defines the LLDAP module: the accounts of the people, their
// groups and passwords, for programs that ask over LDAP.
//
// - module.cue:     metadata and config schema
// - components.cue: the one component, `lldap`
//
// One pod with one volume, which holds an SQLite database. No password and no
// key passes through the module: they come from a Secret that exists before the
// apply.
//
// Upstream: https://github.com/lldap/lldap
package lldap

import (
	"list"
	"strings"
	id "opmodel.dev/modules/lldap/identity"
	m "opmodel.dev/core@v1"
	res "opmodel.dev/catalogs/opm/resources/v1beta2"
)

m.#Module

metadata: {
	name:        "lldap"
	modulePath:  id.ModulePath
	version:     id.Version
	description: "LLDAP - accounts and groups for programs that ask over LDAP"
}

// A DNS name: the host name of the page, or the name of a Secret.
_#dnsName: string & strings.MaxRunes(253) & =~"^[a-z0-9]([-a-z0-9.]*[a-z0-9])?$"

#config: {
	// The module relies on the user id, the paths and the tools (curl, jq) of
	// this image. The digest belongs to the default tag, so another tag has none
	// until you set one.
	image: res.#Image & {
		repository: string | *"lldap/lldap"
		tag:        string | *"v0.6.4"
		digest: string | *[
			if tag == "v0.6.4" {"sha256:e788c81d3533c9af927d0ec077103f36c298b542223366da965d39ad3af89703"},
			"",
		][0]
	}

	// Host name of the page with the accounts. Everybody with an account can open
	// that page and change their own mail address there, so let only
	// administrators reach it.
	hostname!: _#dnsName

	// The root of the directory. People are `uid=<name>,ou=people,<baseDN>`, and
	// groups `cn=<name>,ou=groups,<baseDN>`. A later change breaks every program
	// that asks.
	baseDN!: string & =~"^dc=[^,= ]+(,dc=[^,= ]+)*$"

	// Name of the Secret, default `<instance>-lldap`. Keys: JWT_SECRET, KEY_SEED,
	// ADMIN_PASSWORD, and PROGRAM_<name> for each entry of `programs`. While one is
	// missing or unusable, the pod does not start and says which.
	secretName?: _#dnsName

	// The volume with the database. Kubernetes never changes the claim template:
	// DEPLOYMENT_NOTES.md says how the volume grows.
	storage: data: {
		size:          string | *"1Gi"
		storageClass!: string & !=""
	}

	// Groups that are made at the start when they are missing. None is taken away,
	// and who is in them is decided on the page. LLDAP's own groups begin with
	// lldap_ and are always there.
	groups: list.UniqueItems & [...string & !="" & !~"^(?i:lldap_)"]

	// Accounts for programs that ask LLDAP, by name. `read` sees people and
	// groups. `set-passwords` can also set the password of everybody who is not in
	// the group lldap_admin, which a login page needs for a forgotten password.
	// The password is taken from the Secret at each start.
	programs: [=~"^[a-z0-9]([-a-z0-9]*[a-z0-9])?$" & !~"^admin$"]: role!: "read" | "set-passwords"

	// Gateway API HTTPRoute for the page. TLS ends at the gateway.
	httpRoute?: {
		hostnames: [...string] | *[hostname]
		gatewayRef?: {
			name:       string
			namespace?: string
		}
	}

	// A shell script that runs before anything touches the database, for example
	// to put a restored one in place. It runs at EVERY start of the pod, so it looks
	// for its own reason to act. It runs with `sh -e` in /data, with the image and the
	// user of LLDAP, and does not see the Secret. When it fails, LLDAP does not
	// start.
	beforeStart?: script!: string & !=""

	// Requests and limits of each container of the pod, also of the steps before
	// the start.
	resources?: res.#ResourceRequirementsSchema
}

// debugValues exercises the full #config surface for local `cue vet`. It holds
// the name of a Secret and no secret value.
debugValues: {
	image: pullPolicy: "IfNotPresent"
	hostname:   "accounts.example.com"
	baseDN:     "dc=example,dc=com"
	secretName: "debug-lldap"
	storage: data: {
		size:         "1Gi"
		storageClass: "standard"
	}
	groups: ["chat", "admin-pages"]
	programs: login: role: "set-passwords"
	httpRoute: {
		hostnames: ["accounts.example.com"]
		gatewayRef: {
			name:      "example-gateway"
			namespace: "gateway-system"
		}
	}
	beforeStart: script: "echo \"nothing to do\""
	resources: {
		requests: {cpu: "10m", memory: "32Mi"}
		limits: {memory: "128Mi"}
	}
}
