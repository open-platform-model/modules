// Package forgejo defines the Forgejo module: a self-hosted git forge.
//
// - module.cue:     metadata and config schema
// - components.cue: the one component, `forgejo`
//
// One pod with one volume: repositories, SQLite database and uploads. No
// password and no key passes through the module: they come from a Secret that
// exists before the apply.
//
// Upstream: https://forgejo.org
package forgejo

import (
	"strings"
	id "opmodel.dev/modules/forgejo/identity"
	m "opmodel.dev/core@v1"
	res "opmodel.dev/catalogs/opm/resources/v1beta2"
)

m.#Module

metadata: {
	name:        "forgejo"
	modulePath:  id.ModulePath
	version:     id.Version
	description: "Forgejo - self-hosted git forge with its data on one volume"
}

// A DNS name: the host name of the forge, or the name of a Secret.
_#dnsName: string & strings.MaxRunes(253) & =~"^[a-z0-9]([-a-z0-9.]*[a-z0-9])?$"

#config: {
	// Forgejo's image without root rights. The module relies on the user id,
	// the paths and the start script of this image. A newer Forgejo changes the
	// database, and an older one cannot read it afterwards. The digest belongs to
	// the default tag, so another tag has none until you set one.
	image: res.#Image & {
		repository: string | *"codeberg.org/forgejo/forgejo"
		tag:        string | *"15.0.15-rootless"
		digest: string | *[
			if tag == "15.0.15-rootless" {"sha256:976f532ed1953db0464b45f7efacaf5a28da77b57cd2ce56fb5c00a4bc2d8507"},
			"",
		][0]
	}

	// Host name of the forge. The web address `https://<hostname>/`, the SSH
	// name and the route follow from it.
	hostname!: _#dnsName

	// Name of the Secret, default `<instance>-forgejo`. Keys: SECRET_KEY,
	// INTERNAL_TOKEN, JWT_SECRET, LFS_JWT_SECRET, ADMIN_PASSWORD with `admin`, and
	// SSH_HOST_KEY with `ssh`.
	// While a key is missing, the pod does not start and its event names the key.
	secretName?: _#dnsName

	// First account, with admin rights. Made only while the forge has no
	// account, and Forgejo asks for a new password at the first login. Without
	// `admin` the module makes none. The pattern leaves out two names that Forgejo
	// keeps for itself.
	admin?: {
		username!: string & !="" & !~"^(?i:admin|user)$"
		email!:    string & !=""
	}

	// Git over SSH. `ssh: {}` switches it on. `port` is the port of the Service
	// and the one in the clone address. The Secret then needs SSH_HOST_KEY, the
	// private key by which a client recognizes the forge, without a passphrase.
	ssh?: port: int & >0 & <=65535 | *22

	// The volume with everything that Forgejo stores. Kubernetes never changes
	// the claim template: DEPLOYMENT_NOTES.md says how the volume grows.
	storage: data: {
		size:          string | *"10Gi"
		storageClass!: string & !=""
	}

	// Gateway API HTTPRoute for the web pages. TLS ends at the gateway.
	httpRoute?: {
		hostnames: [...string] | *[hostname]
		gatewayRef?: {
			name:       string
			namespace?: string
		}
	}

	// A shell script that runs before anything touches the database, for example
	// to put a restored one in place. It runs at EVERY start of the pod, so it looks
	// for its own reason to act. It runs with `sh -e` in /var/lib/gitea, with the image and
	// the user of Forgejo, and does not see the Secret. When it fails, Forgejo
	// does not start.
	beforeStart?: script!: string & !=""

	// Requests and limits of each container of the pod, also of the two steps
	// before the start.
	resources?: res.#ResourceRequirementsSchema

	// Settings of Forgejo by Forgejo's own names: section, then key. The section
	// "" holds the settings above the first section, such as APP_NAME. Neither OPM
	// nor Forgejo reports a misspelled name. The values are stored in the cluster
	// in clear, so no password belongs here.
	settings: {
		[string]: [string]: string | number | bool

		server: {
			ROOT_URL:   string | *"https://\(hostname)/"
			DOMAIN:     string | *hostname
			SSH_DOMAIN: string | *hostname
			// SSH_PORT is ssh.port, set by the component while it is absent here.
		}
		service: {
			DISABLE_REGISTRATION: bool | *true
			REQUIRE_SIGNIN_VIEW:  bool | *true
		}
		actions: {
			ENABLED: bool | *false
			// In memory and new at each start of the pod, so that no copy of the volume
			// can sign as a job of this forge.
			ID_TOKEN_SIGNING_PRIVATE_KEY_FILE: string | *"/etc/forgejo/actions-id-token.pem"
		}
		packages: ENABLED: bool | *false
		// Signs with JWT_SECRET of the Secret. With RS256, Forgejo's own default, it
		// signs with a key that it writes to the volume.
		oauth2: JWT_SIGNING_ALGORITHM: string | *"HS256"

		// Refused: what the module sets itself. (?i), because the image writes each
		// section in small letters and Forgejo ignores a key in small letters.
		[=~"[A-Z]"]:      error("write the name of the section in small letters")
		[=~"^database$"]: error("the section database is refused: leave it out, the module keeps an SQLite database on its volume")
		security: {
			[=~"(?i)^(SECRET_KEY|INTERNAL_TOKEN)(_URI)?(__FILE)?$"]: error("this key is refused here: put it into the Secret (secretName)")
			[=~"(?i)^INSTALL_LOCK(__FILE)?$"]:                       error("INSTALL_LOCK is refused: leave it out, the module always sets it, so that nobody meets the install page")
		}
		oauth2: [=~"(?i)^JWT_SECRET(_URI)?(__FILE)?$"]: error("this key is refused here: put it into the Secret (secretName)")
		server: {
			[=~"(?i)^LFS_JWT_SECRET(_URI)?(__FILE)?$"]:          error("this key is refused here: put it into the Secret (secretName)")
			[=~"(?i)^HTTP_PORT(__FILE)?$"]:                      error("HTTP_PORT is refused: the Service always has port 80. For another web address set ROOT_URL")
			[=~"(?i)^(DISABLE_SSH|START_SSH_SERVER)(__FILE)?$"]: error("this setting is refused: the field ssh switches SSH on, and without it SSH is off")
			[=~"(?i)^SSH_SERVER_HOST_KEYS(__FILE)?$"]:           error("SSH_SERVER_HOST_KEYS is refused: put the key into the Secret (secretName) as SSH_HOST_KEY")
			[=~"(?i)^SSH_LISTEN_PORT(__FILE)?$"]:                error("SSH_LISTEN_PORT is refused: set ssh.port for the Service, and SSH_PORT for another port in the clone address")
		}
	}
}

// debugValues exercises the full #config surface for local `cue vet`. It holds
// the name of a Secret and no secret value.
debugValues: {
	image: pullPolicy: "IfNotPresent"
	hostname:   "git.example.com"
	secretName: "debug-forgejo"
	admin: {
		username: "alice"
		email:    "alice@example.com"
	}
	ssh: port: 22
	storage: data: {
		size:         "10Gi"
		storageClass: "standard"
	}
	httpRoute: {
		hostnames: ["git.example.com"]
		gatewayRef: {
			name:      "example-gateway"
			namespace: "gateway-system"
		}
	}
	beforeStart: script: "echo \"nothing to do\""
	resources: {
		requests: {cpu: "50m", memory: "256Mi"}
		limits: {memory: "1Gi"}
	}
	settings: {
		"": APP_NAME:                                         "Example forge"
		"cron.update_checker": ENABLED:                       false
		"repository.pull-request": WORK_IN_PROGRESS_PREFIXES: "WIP:,DRAFT:"
	}
}
