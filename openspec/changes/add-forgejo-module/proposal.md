## Why

The fleet has no module for a git forge, so every installation of Forgejo is a hand-written set of
manifests. A forge also needs more care than most apps: it stores secrets of its own next to the
data, it changes its database on an update, and with its default settings anybody can sign up.

## What Changes

**New module directory `forgejo/` (release class `feat:`):**

- One stateful component `forgejo`: StatefulSet with one copy, one claim, a Service and an optional
  HTTPRoute. The database is SQLite, on the same volume as the repositories.
- Every password and key comes from one Secret that exists before the apply. The module renders no
  Secret and takes no value of one.
- The pod runs its steps in a fixed order: a script of the End-user (optional), the change of the
  database, the first account (optional), Forgejo.
- With no `settings`, sign-up is closed, nothing is shown without a login, and Actions and the
  package registry are off. Any setting of Forgejo can be given by Forgejo's own names.
- Git over SSH is off until `ssh` is set. The SSH key of the server comes from the Secret too.
- Registered in `release-please-config.json` and `.release-please-manifest.json` at `1.0.0`.

Path major: the module publishes as `opmodel.dev/modules/forgejo@v1`. No other train publishes
this path, so the cross-train major separation rule holds.

**Not included:** other databases, a backup (the README says what to save), runners for Actions,
passwords for other services such as a mail server, a route for an address below a path, and Service annotations or a load balancer
class, for which the catalog has no field.

## User stories

- As an End-user, I want a forge from a few values and one Secret, so that I write no manifests.
- As an End-user, I want an installation without settings to be closed, so that a forgotten line costs a feature and not access.
- As an End-user, I want the pod to stop and name a missing key, so that Forgejo never runs with an empty one.
- As an End-user, I want any setting by the name in Forgejo's manual, so that I do not wait for a module release.
- As an End-user, I want to run a script before Forgejo starts, so that a restored database is in place in time.

## Before / After

**Before**

none

**After**

```cue
// forgejo/module.cue
#config: {
	image: res.#Image & {
		repository: string | *"codeberg.org/forgejo/forgejo"
		tag:        string | *"15.0.15-rootless"
		digest:     string | *"sha256:976f532ed1953db0464b45f7efacaf5a28da77b57cd2ce56fb5c00a4bc2d8507" // "" with another tag
	}
	hostname!:   string // a DNS name: git.example.com
	secretName?: string // default <instance>-forgejo
	admin?: {username!: string, email!: string} // not `admin` or `user`, which Forgejo keeps for itself
	ssh?: port: int & >0 & <=65535 | *22 // needs SSH_HOST_KEY in the Secret
	storage: data: {size: string | *"10Gi", storageClass!: string & !=""}
	httpRoute?: {hostnames: [...string] | *[hostname], gatewayRef?: {name: string, namespace?: string}}
	beforeStart?: script!: string & !=""
	resources?: res.#ResourceRequirementsSchema // for each container of the pod

	// Forgejo's own sections and keys, "" for the keys without a section.
	settings: [section=string]: [key=string]: string | number | bool
	settings: {
		server: {
			ROOT_URL:   string | *"https://\(hostname)/"
			DOMAIN:     string | *hostname
			SSH_DOMAIN: string | *hostname
		}
		service: {DISABLE_REGISTRATION: bool | *true, REQUIRE_SIGNIN_VIEW: bool | *true}
		actions: {ENABLED: bool | *false, ID_TOKEN_SIGNING_PRIVATE_KEY_FILE: string | *"/etc/forgejo/actions-id-token.pem"}
		packages: ENABLED: bool | *false
		oauth2: JWT_SIGNING_ALGORITHM: string | *"HS256"
	}
	// Refused, each with a text that says what to do instead: the section `database`;
	// security.SECRET_KEY, INTERNAL_TOKEN and INSTALL_LOCK; oauth2.JWT_SECRET;
	// server.LFS_JWT_SECRET, HTTP_PORT, SSH_LISTEN_PORT, SSH_SERVER_HOST_KEYS, START_SSH_SERVER and DISABLE_SSH;
	// the _URI forms of the four keys, and the __FILE form of each. In capital and small letters.
}

// forgejo/components.cue
#components: forgejo: {
	bp.#StatefulWorkload, tr.#Expose, tr.#SecurityContext, tr.#GracefulShutdown, tr.#WorkloadIdentity
	tr.#HttpRoute // with httpRoute
}
```

Rendered objects for an instance `git`: StatefulSet and Service `git-forgejo`, the claim
`data-git-forgejo-0` from the claim template, and HTTPRoute `git-forgejo` when `httpRoute` is set.
The Service has port 80, and `ssh.port` when `ssh` is set.

The Secret:

| Key | Needed | Read by |
| --- | --- | --- |
| `SECRET_KEY`, `INTERNAL_TOKEN`, `JWT_SECRET`, `LFS_JWT_SECRET` | always | setup, forgejo |
| `SSH_HOST_KEY`, a private key without a passphrase | when `ssh` is set | setup, forgejo |
| `ADMIN_PASSWORD` | when `admin` is set | setup |

## Catalog contract

`opmodel.dev/core@v1` v1.2.0 and `opmodel.dev/catalogs/opm@v5` v5.0.0, as in the other modules on
catalog 5. No `task deps:update` is needed first, and no new catalog member. The module uses
catalog blueprints and traits only.

## Impact

- `forgejo/`: new, `feat:`. No path major moves, and no other module directory is touched.
- The End-user needs the opm CLI and the controller 1.5.0 or later, a Platform that serves catalog
  5, and creates the Secret before the apply.

## Enhancement

None.
