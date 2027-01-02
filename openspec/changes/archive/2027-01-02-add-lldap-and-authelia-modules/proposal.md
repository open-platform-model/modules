## Why

Every service of an installation has accounts of its own. With an identity provider, each person has one
account, and one place says which services it opens. The fleet has no module for one.

## What Changes

**New module directory `lldap/` (release class `feat:`):** the accounts.

- One stateful component `lldap`: StatefulSet with one copy, one claim, a Service (LDAP and the page with the
  accounts) and an optional HTTPRoute. The database is SQLite, on the claim.
- Before LLDAP starts, `setup` makes the groups in `groups` and the accounts for programs in `programs` that are
  missing. It takes no group away, and touches no account of a person.

**New module directory `authelia/` (release class `feat:`):** the login page.

- One stateful component `authelia`: StatefulSet with one copy, one claim, a Service and an optional HTTPRoute. The
  database is SQLite, on the claim. Accounts come from an LDAP server.
- Each entry of `clients` is a service that lets Authelia sign people in with OpenID Connect. It names the groups
  that it opens for, any one of which is enough, and whether it asks for a second factor. Everybody else is refused.
- Any other setting of Authelia can be given by Authelia's own names.

**Both:**

- Every password and key comes from one Secret that exists before the apply. The module renders no Secret and takes
  no value of one. A missing, empty or unusable key stops the pod and is named.
- The pod runs under the Pod Security level `restricted`, with a read-only root.
- Registered in `release-please-config.json` and `.release-please-manifest.json` at `1.0.0`.

Path major: the modules publish as `opmodel.dev/modules/lldap@v1` and `opmodel.dev/modules/authelia@v1`. No other
train publishes these paths, so the cross-train major separation rule holds.

**Not included:** other databases, more than one copy, a session store outside the pod, accounts in a file, LDAP over
TLS for LLDAP, mail from LLDAP, a backup (the README says what to save).

## User stories

- As an End-user, I want one account per person for all services, so that nobody keeps a password for each of them.
- As an End-user, I want a new account to open nothing, so that a forgotten step costs a feature and not access.
- As an End-user, I want to say per service which groups it opens for and whether it asks for a second factor, so that admin pages are closed better than the others.
- As a person with an account, I want to reset a forgotten password by mail, so that I wait for nobody.
- As an End-user, I want the pod to stop and name a missing or empty key, so that nobody signs in with a forged login.
- As an End-user, I want any setting by the name in Authelia's manual, so that I do not wait for a module release.

## Before / After

**Before**

none

**After**

```cue
// lldap/module.cue
#config: {
	image: res.#Image & {repository: string | *"lldap/lldap", tag: string | *"v0.6.4", digest: string | *"sha256:e788c81d3533c9af927d0ec077103f36c298b542223366da965d39ad3af89703"} // "" with another tag
	hostname!:   string // a DNS name, of the page with the accounts
	baseDN!:     string // dc=example,dc=com
	secretName?: string // default <instance>-lldap
	storage: data: {size: string | *"1Gi", storageClass!: string & !=""}
	groups: [...string] // made when missing
	// Accounts for programs that ask LLDAP, made when missing. The password comes from the Secret at each start.
	programs: [name=string]: role!: "read" | "set-passwords"
	httpRoute?: {hostnames: [...string] | *[hostname], gatewayRef?: {name: string, namespace?: string}}
	beforeStart?: script!: string & !=""
	resources?: res.#ResourceRequirementsSchema
}

// authelia/module.cue
#config: {
	image: res.#Image & {repository: string | *"authelia/authelia", tag: string | *"4.39.28", digest: string | *"sha256:bd97cff4fcbf715b5ff1f9ae286afbe6033afce385302520b0368122d43a6f54"} // "" with another tag
	hostname!:     string // a DNS name: login.example.com
	cookieDomain!: string // where the browser sends the sign-in: login.example.com
	secretName?:   string // default <instance>-authelia
	ldap: {address!: string, baseDN!: string, user!: string, implementation: string | *"lldap"}
	smtp?: {address!: string, sender!: string, username!: string} // without it, mails go into a file in the pod
	mailTexts?: [string]: string // by the file names of Authelia's templates
	clients: [id=string]: {redirectURIs!: [...string], groups!: [string, ...string], secondFactor: bool | *true, secretHash!: string, secretIn: "form" | *"header"}
	storage: data: {size: string | *"1Gi", storageClass!: string & !=""}
	httpRoute?: {hostnames: [...string] | *[hostname], gatewayRef?: {name: string, namespace?: string}}
	beforeStart?: script!: string & !=""
	resources?: res.#ResourceRequirementsSchema

	settings: {...} // Authelia's own sections and keys
	settings: {
		theme: string | *"auto"
		authentication_backend: refresh_interval: string | *"1 minute"
		notifier: disable_startup_check: bool | *true
	}
	// Refused, each with a text that says what to do instead: server.address and server.tls; the section storage;
	// session.secret and session.cookies; authentication_backend.file; authentication_backend.ldap.address,
	// implementation, base_dn, user and password; identity_validation.reset_password.jwt_secret; notifier.filesystem;
	// notifier.smtp.address, sender, username and password; identity_providers.oidc.hmac_secret, jwks, clients and
	// authorization_policies.
}

// both components.cue
#components: <name>: {
	bp.#StatefulWorkload, tr.#Expose, tr.#SecurityContext, tr.#WorkloadIdentity
	res.#ConfigMaps // authelia
	tr.#HttpRoute   // with httpRoute
}
```

Rendered objects for an instance `people` of lldap: StatefulSet and Service `people-lldap` (ports 80 for the page, 3890
for LDAP), the claim `data-people-lldap-0`, and HTTPRoute `people-lldap` with `httpRoute`. For an instance `login` of
authelia: StatefulSet and Service `login-authelia` (port 80), the claim `data-login-authelia-0`, a ConfigMap with the
settings, and HTTPRoute `login-authelia` with `httpRoute`.

The Secrets, each read by `setup` alone:

| Module | Key | Needed |
| --- | --- | --- |
| lldap | `JWT_SECRET`, `KEY_SEED`, `ADMIN_PASSWORD` | always |
| lldap | `PROGRAM_<name>`, a password | for each entry of `programs` |
| authelia | `SESSION_SECRET`, `STORAGE_ENCRYPTION_KEY`, `RESET_PASSWORD_JWT_SECRET`, `LDAP_PASSWORD` | always |
| authelia | `OIDC_HMAC_SECRET`, and `OIDC_PRIVATE_KEY`, an RSA key as PEM | with at least one entry in `clients` |
| authelia | `SMTP_PASSWORD` | with `smtp` |

## Catalog contract

`opmodel.dev/core@v1` v1.2.0 and `opmodel.dev/catalogs/opm@v5` v5.0.0, as in the other modules on catalog 5. No
`task deps:update` is needed first, and no new catalog member. The modules use catalog blueprints, resources and traits
only.

## Impact

- `lldap/` and `authelia/`: new, `feat:`. No path major moves, and no other module directory is touched.
- The End-user needs the opm CLI and the controller 1.5.0 or later, a Platform that serves catalog 5, and creates the
  Secrets before the apply.

## Enhancement

None.
