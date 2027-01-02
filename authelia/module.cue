// Package authelia defines the Authelia module: a login page, and sign-in with
// OpenID Connect for other services.
//
// - module.cue:     metadata and config schema
// - components.cue: the one component, `authelia`
//
// One pod with one volume, which holds an SQLite database with the second factors.
// The accounts come from an LDAP server. No password and no key passes through the
// module: they come from a Secret that exists before the apply.
//
// Upstream: https://www.authelia.com
package authelia

import (
	"strings"
	id "opmodel.dev/modules/authelia/identity"
	m "opmodel.dev/core@v1"
	res "opmodel.dev/catalogs/opm/resources/v1beta2"
)

m.#Module

metadata: {
	name:        "authelia"
	modulePath:  id.ModulePath
	version:     id.Version
	description: "Authelia - login page with second factor and OpenID Connect"
}

// A DNS name: a host name, or the name of a Secret.
_#dnsName: string & strings.MaxRunes(253) & =~"^[a-z0-9]([-a-z0-9.]*[a-z0-9])?$"

#config: {
	// The module relies on the paths of this image. A newer Authelia changes the
	// database, and an older one cannot read it afterwards. The digest belongs to
	// the default tag, so another tag has none until you set one.
	image: res.#Image & {
		repository: string | *"authelia/authelia"
		tag:        string | *"4.39.28"
		digest: string | *[
			if tag == "4.39.28" {"sha256:bd97cff4fcbf715b5ff1f9ae286afbe6033afce385302520b0368122d43a6f54"},
			"",
		][0]
	}

	// Host name of the login page, `cookieDomain` or a name below it. Face, finger
	// and security keys are tied to it: after a change each one has to be added again.
	hostname!: _#dnsName

	// The domain to which the browser sends the sign-in, `hostname` or one above it.
	// Take `hostname`, which is enough for `clients`. With example.com every service
	// there receives it, and whoever broke into one can go on as the person. Only a
	// gateway that asks Authelia about single requests needs that.
	cookieDomain!: _#dnsName & =~"\\."

	// Name of the Secret, default `<instance>-authelia`. Keys: SESSION_SECRET,
	// STORAGE_ENCRYPTION_KEY, RESET_PASSWORD_JWT_SECRET and LDAP_PASSWORD, with
	// `clients` also OIDC_HMAC_SECRET and OIDC_PRIVATE_KEY, and with `smtp`
	// SMTP_PASSWORD. While one is missing or unusable, the pod does not start and
	// says which.
	secretName?: _#dnsName

	// The LDAP server with the accounts. `user` is the whole name of the account
	// with which Authelia asks. For a forgotten password it must be allowed to set
	// the password of other people. `implementation` is one of Authelia's names.
	ldap: {
		address!:       string & =~"^ldap(s|i)?://"
		baseDN!:        string & !=""
		user!:          string & !=""
		implementation: string | *"lldap"
	}

	// The mail server for forgotten passwords and for the codes that Authelia
	// asks for before somebody adds a second factor. Without `smtp`, each mail goes
	// into the file /tmp/notification.txt in the pod.
	smtp?: {
		// submission://mail.example.com:587 with STARTTLS, submissions://…:465 with TLS
		address!:  string & =~"^(smtp|submission|submissions)://"
		sender!:   string & =~"@"
		username!: string & !=""
	}

	// Services that let Authelia sign people in, by their client id. Each opens
	// for the people in any one of its `groups`, and for nobody else.
	clients: [=~"^[a-z0-9]([-a-z0-9]*[a-z0-9])?$"]: {
		// The addresses of the service to which the browser goes back, in full.
		redirectURIs!: [string & =~"^https://", ...string & =~"^https://"]
		groups!: [string & !="", ...string & !=""]
		// Ask for a second factor at this service.
		secondFactor: bool | *true
		// Hash of the client secret, the output of: authelia crypto hash generate
		// pbkdf2. The secret itself belongs to the service.
		secretHash!: string & =~"^\\$[a-z0-9-]+\\$" & !~"^\\$(plaintext|base64)\\$"
		// Where the service puts its secret when it asks for a token: into the header
		// of the request, or as `client_secret` into the form. Authelia refuses the other.
		secretIn: "form" | *"header"
	}

	// Texts of your own for the mails, by the file names of Authelia's templates. A
	// mail without one stays as it is. The line ends become those of a mail.
	mailTexts?: [=~"^(Event|IdentityVerificationJWT|IdentityVerificationOTC)\\.(html|txt)$"]: string & !=""

	// The volume with the database. Kubernetes never changes the claim template:
	// DEPLOYMENT_NOTES.md says how the volume grows.
	storage: data: {
		size:          string | *"1Gi"
		storageClass!: string & !=""
	}

	// Gateway API HTTPRoute for the login page. TLS ends at the gateway, which has
	// to set X-Forwarded-Proto.
	httpRoute?: {
		hostnames: [...string] | *[hostname]
		gatewayRef?: {
			name:       string
			namespace?: string
		}
	}

	// A shell script that runs before anything touches the database, for example
	// to put a restored one in place. It runs at EVERY start of the pod, so it looks
	// for its own reason to act. It runs with `sh -e` in /data, with the image of
	// Authelia, and does not see the Secret. When it fails, Authelia does not start.
	beforeStart?: script!: string & !=""

	// Requests and limits of each container of the pod, also of the steps before
	// the start.
	resources?: res.#ResourceRequirementsSchema

	// Settings of Authelia by Authelia's own names. Authelia does not start with a
	// name that it does not know. The values are stored in the cluster in clear, so
	// no password belongs here.
	settings: {
		...

		theme: string | *"auto"

		// How long Authelia may keep what it knows about a person. A person who
		// leaves a group is refused after this time.
		authentication_backend: {
			...
			refresh_interval: string | *"1 minute"

			[=~"^file$"]: error("this section is refused: the accounts come from the LDAP server in the field ldap")
			ldap?: {
				...
				[=~"^(address|base_dn|user|implementation)$"]: error("this setting is refused here: set it in the field ldap")
				[=~"^password$"]:                              error("this key is refused here: put it into the Secret (secretName) as LDAP_PASSWORD")
			}
		}

		// Off, because else a mail server that is away keeps everybody out.
		notifier: {
			...
			disable_startup_check: bool | *true

			[=~"^template_path$"]: error("this setting is refused: put your texts into the field mailTexts")
			[=~"^filesystem$"]:    error("this section is refused: without the field smtp, mails go into /tmp/notification.txt in the pod")
			smtp?: {
				...
				[=~"^(address|sender|username)$"]: error("this setting is refused here: set it in the field smtp")
				[=~"^password$"]:                  error("this key is refused here: put it into the Secret (secretName) as SMTP_PASSWORD")
			}
		}

		// Refused: what the module sets itself.
		[=~"^storage$"]: error("the section storage is refused: leave it out, the module keeps an SQLite database on its volume, and STORAGE_ENCRYPTION_KEY comes from the Secret (secretName)")
		server?: {
			...
			[=~"^(address|tls)$"]:       error("this setting is refused: leave it out, the Service always has port 80, and TLS ends at the gateway")
			[=~"^disable_healthcheck$"]: error("this setting is refused: leave it out, Kubernetes asks Authelia itself")
		}
		session?: {
			...
			[=~"^secret$"]:           error("this key is refused here: put it into the Secret (secretName) as SESSION_SECRET")
			[=~"^(cookies|domain)$"]: error("this setting is refused: set the fields hostname and cookieDomain")
		}
		identity_validation?: {
			...
			reset_password?: {
				...
				[=~"^jwt_secret$"]: error("this key is refused here: put it into the Secret (secretName) as RESET_PASSWORD_JWT_SECRET")
			}
		}
		identity_providers?: {
			...
			oidc?: {
				...
				[=~"^(clients|authorization_policies)$"]: error("this setting is refused: use the field clients")
				[=~"^hmac_secret$"]:                      error("this key is refused here: put it into the Secret (secretName) as OIDC_HMAC_SECRET")
				[=~"^jwks$"]:                             error("this key is refused here: put it into the Secret (secretName) as OIDC_PRIVATE_KEY")
			}
		}
	}
}

// debugValues exercises the full #config surface for local `cue vet`. It holds
// the name of a Secret and no secret value.
debugValues: {
	image: pullPolicy: "IfNotPresent"
	hostname:     "login.example.com"
	cookieDomain: "login.example.com"
	secretName:   "debug-authelia"
	ldap: {
		address: "ldap://people-lldap.people.svc:3890"
		baseDN:  "dc=example,dc=com"
		user:    "uid=login,ou=people,dc=example,dc=com"
	}
	smtp: {
		address:  "submission://mail.example.com:587"
		sender:   "Example <login@example.com>"
		username: "login@example.com"
	}
	clients: {
		chat: {
			redirectURIs: ["https://chat.example.com/oauth/oidc/callback"]
			groups: ["chat", "family", "admins"]
			secondFactor: false
			secretHash:   "$pbkdf2-sha512$310000$c8p78n7pUMln0jzvd4aK4Q$JNRBzwAo0ek5qKn50cFzzvE9RXV88h1wJn5KGiHrD0YKtZaR/nCb2CJPOsKaPK0hjf.9yHxzQGZziziccp6Yng"
		}
		admin: {
			redirectURIs: ["https://admin.example.com/oauth2/callback"]
			groups: ["admin-pages", "admins"]
			secretHash: "$pbkdf2-sha512$310000$c8p78n7pUMln0jzvd4aK4Q$JNRBzwAo0ek5qKn50cFzzvE9RXV88h1wJn5KGiHrD0YKtZaR/nCb2CJPOsKaPK0hjf.9yHxzQGZziziccp6Yng"
		}
	}
	storage: data: {
		size:         "1Gi"
		storageClass: "standard"
	}
	httpRoute: {
		hostnames: ["login.example.com"]
		gatewayRef: {
			name:      "example-gateway"
			namespace: "gateway-system"
		}
	}
	beforeStart: script: "echo \"nothing to do\""
	mailTexts: "IdentityVerificationJWT.txt": """
		Hello {{ .DisplayName }},
		choose a new password here: {{ .LinkURL }}
		"""
	resources: {
		requests: {cpu: "20m", memory: "96Mi"}
		limits: {memory: "512Mi"}
	}
	settings: {
		webauthn: enable_passkey_login: true
		regulation: max_retries:        5
	}
}
