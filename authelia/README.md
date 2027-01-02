# authelia

[Authelia](https://www.authelia.com/): one login page for many services. People sign in there, with a second factor where
you ask for one, and services take that sign-in over OpenID Connect. One pod, with an SQLite database on one volume. On
the OPM v2 line (`opmodel.dev/catalogs/opm@v5` + `opmodel.dev/core@v1`; module path `opmodel.dev/modules/authelia@v1`).

- **Default version**: `authelia/authelia:4.39.28`, fixed by digest
- **Needs**: the opm CLI and the controller 1.5.0 or later, a Platform that serves catalog 5, a storage class, a
  gateway with TLS, and an LDAP server with the accounts, such as the module `lldap`

## Install

### 1. Make the Secret

It must exist in the namespace of the instance before the apply. Its default name is `<instance>-authelia`. These
commands make it for an instance `login` in the namespace `login`:

```bash
openssl genrsa -out oidc.pem 4096
kubectl create secret generic login-authelia --namespace login \
  --from-literal=SESSION_SECRET="$(openssl rand -hex 32)" \
  --from-literal=STORAGE_ENCRYPTION_KEY="$(openssl rand -hex 32)" \
  --from-literal=RESET_PASSWORD_JWT_SECRET="$(openssl rand -hex 32)" \
  --from-literal=LDAP_PASSWORD="the password of ldap.user" \
  --from-literal=OIDC_HMAC_SECRET="$(openssl rand -hex 32)" \
  --from-file=OIDC_PRIVATE_KEY=oidc.pem \
  --from-literal=SMTP_PASSWORD="the password of smtp.username"
rm oidc.pem
```

| Key | What it is |
| --- | --- |
| `SESSION_SECRET` | Protects the sign-ins. 32 characters or more, as all keys here that are made with `openssl rand`. |
| `STORAGE_ENCRYPTION_KEY` | Encrypts second factors in the database. **Keep a copy: with another one, Authelia does not start with the old database.** |
| `RESET_PASSWORD_JWT_SECRET` | Signs the links for forgotten passwords. |
| `LDAP_PASSWORD` | The password of `ldap.user`. |
| `OIDC_HMAC_SECRET` | Only with `clients`. Signs the tokens that services get. |
| `OIDC_PRIVATE_KEY` | Only with `clients`. An RSA key as PEM, without a passphrase. Signs who somebody is. |
| `SMTP_PASSWORD` | Only with `smtp`. |

While the Secret or a key is missing, the pod does not start, and `kubectl describe pod --namespace login login-authelia-0`
names the key. When a key is empty or too short, `setup` stops, and
`kubectl logs --namespace login login-authelia-0 -c setup` names it. A changed key counts from the next pod on.

### 2. Write the values

```cue
values: {
	hostname:     "login.example.com"
	cookieDomain: "login.example.com"
	ldap: {
		address: "ldap://people-lldap.people.svc:3890"
		baseDN:  "dc=example,dc=com"
		user:    "uid=login,ou=people,dc=example,dc=com"
	}
	smtp: {
		address:  "submission://mail.example.com:587"
		sender:   "login@example.com"
		username: "login@example.com"
	}
	storage: data: storageClass: "standard"
	httpRoute: gatewayRef: {name: "example-gateway", namespace: "gateway-system"}
}
```

Apply them as a `ModuleInstance` of the controller, or with the opm CLI.

### 3. Connect a service

Nobody can use a service until it stands in `clients`, and then only the people in one of its groups.

1. Make a secret and its hash. The service gets the secret, and the values get the hash:

   ```bash
   docker run --rm authelia/authelia:4.39.28 authelia crypto hash generate pbkdf2 --random --random.length 64
   ```

2. Add the service:

   ```cue
   clients: chat: {
   	redirectURIs: ["https://chat.example.com/oauth/oidc/callback"]
   	groups: ["chat", "family"]
   	secondFactor: false
   	secretHash:   "$pbkdf2-sha512$310000$..."
   }
   ```

3. Tell the service these values. Its manual says which address it wants in `redirectURIs`.

   | What | Value |
   | --- | --- |
   | Issuer | `https://login.example.com` |
   | Discovery | `https://login.example.com/.well-known/openid-configuration` |
   | Client id | the name in `clients`, here `chat` |
   | Client secret | the secret of step 1, sent as `client_secret_basic`. A service that sends it as `client_secret_post` gets `secretIn: "form"` |
   | Scopes | `openid profile email groups` |

The service itself has to reach `https://login.example.com` too, not only the browser. The name has to lead to the same gateway from
inside its cluster.

**Let no service join accounts by their mail address,** also not for a while. Where people can change their own address, one
of them can take the address of somebody else, and with it the account. What a service gets in `sub` belongs to one person
and never changes. This shows it, for a service whose accounts you link by hand. The first command gives `anna` hers before she
came for the first time. It fails when she has one already, and that one counts:

```bash
kubectl exec --namespace login login-authelia-0 -c authelia -- authelia storage user identifiers add anna
kubectl exec --namespace login login-authelia-0 -c authelia -- \
  sh -c 'authelia storage user identifiers export --file /tmp/who.yml >/dev/null && cat /tmp/who.yml && rm /tmp/who.yml'
```

**Never give the name of a person who left to somebody else.** To the services it is the same person.

## Who gets in

- **Each service opens for the groups that it names.** Any one of them is enough. Everybody else is refused at the login page, also
  with the right password. So a group can stand for one service, such as `chat`, and another one for people who get several
  services at once, such as `family`: name it at each service that it opens. A service that looks at the groups itself has to know both.
- **Services ask for a second factor** unless `secondFactor` is `false`. ⚠ Whoever reads somebody's mail gets past it: a reset sets
  the password, and a code by mail is enough to remove the second factor and add another. With
  `settings: identity_validation: elevated_session: require_second_factor: true` the page asks for the one that is there first. Who
  has lost theirs then needs you: `authelia storage user totp delete <name>` in the pod.
- **Who leaves a group is refused within a minute** (`settings: authentication_backend: refresh_interval`). A sign-in that a
  service has already taken over lasts as long as that service keeps it.
- **Three wrong passwords within 2 minutes pause the account for 5 minutes** (`settings: regulation`). A new password by mail does
  not end the pause, and the page calls it wrong until the 5 minutes are over.
- **A new password ends no sign-in.** A browser that is signed in stays so, and opens further services. When somebody else knew the
  password, delete the pod too: that ends all sign-ins at the login page. Those in the services end by themselves.
- A gateway that asks Authelia about each request (`access_control`) is refused everything until you set `settings: access_control`.

## Configuration

See `#config` in `module.cue`. A required field has no default.

| Field | Default | Effect |
| --- | --- | --- |
| `hostname` | required | Host name of the login page. ⚠ Face, finger and security keys are tied to it. |
| `cookieDomain` | required | The domain to which the browser sends the sign-in. Take the same name as `hostname`. ⚠ With a wider one, such as `example.com`, every service there receives it, and whoever broke into one of them can go on as the person, past the second factor too. Only a gateway that asks Authelia about single requests needs that. |
| `ldap` | required | `address`, `baseDN` and `user` (its whole name). `implementation` (default `lldap`) is one of [Authelia's names](https://www.authelia.com/configuration/first-factor/ldap/#implementation). |
| `storage.data.storageClass` | required | Storage class of the volume. It cannot change later. |
| `storage.data.size` | `1Gi` | Size of the volume. To make it larger, see [DEPLOYMENT_NOTES.md](DEPLOYMENT_NOTES.md). |
| `secretName` | `<instance>-authelia` | Name of the Secret. |
| `smtp` | unset | `address`, `sender` and `username` of the mail server. See [Mail](#mail). |
| `clients` | `{}` | The services, by client id: `redirectURIs`, `groups` (any one of them opens it), `secondFactor` (default `true`), `secretHash`, and `secretIn`: whether the service sends its secret in the `header` (default) or in the `form`. Authelia refuses the other one. |
| `httpRoute` | unset | Gateway API HTTPRoute for the login page: `hostnames` (default: `hostname`) and `gatewayRef`. Without `gatewayRef` the route belongs to no gateway. |
| `beforeStart.script` | unset | Shell script that runs with `sh -e` in `/data` before anything touches the database. It runs at every start and does not see the Secret. When it fails, Authelia does not start. |
| `mailTexts` | unset | Texts of your own for the mails. See [Mail](#mail). |
| `resources` | unset | Requests and limits of each container of the pod. Authelia takes about 65 MiB of memory, and more for a moment at each sign-in. |
| `image` | Authelia 4.39.28 | `repository`, `tag`, `digest`, `pullPolicy`. The default digest belongs to the default tag: with another `tag`, set its `digest` too to keep it fixed. |
| `settings` | see below | Every other setting of Authelia. |

### Settings by Authelia's own names

`settings` takes the sections and keys of [Authelia's configuration](https://www.authelia.com/configuration/prologue/introduction/).

```cue
settings: {
	webauthn: enable_passkey_login: true // sign in with face or finger alone
	session: remember_me: "3 months"
}
```

- **Authelia does not start with a name that it does not know,** and the log of `setup` says which.
- **Write no password into `settings`.** The values are stored in the cluster in clear.
- The module sets these by default, and each can be changed: `theme: "auto"`,
  `authentication_backend: refresh_interval: "1 minute"` and `notifier: disable_startup_check: true`.
- The module sets some settings itself and refuses them here, such as `storage`, `session.cookies`, `server.address` and everything that
  has a field of its own. The error says what to do instead.

### Mail

Authelia sends a mail when somebody forgot the password, and a code before somebody adds a second factor.

- **`smtp.address`:** `submission://<host>:587` uses STARTTLS, `submissions://<host>:465` uses TLS. Authelia sends no password without TLS.
- **A mail server that is away stops nothing but mail.** So Authelia starts with wrong mail settings too. Reset a
  password once after each change of `smtp`.
- **The link for a new password counts for 5 minutes** (`settings: identity_validation: reset_password: jwt_lifespan`).
- **Texts of your own:** `mailTexts` takes them by the [file names and fields of Authelia](https://www.authelia.com/reference/guides/notification-templates/).
  `IdentityVerificationJWT` is the mail with the link for a new password. Set its `.html` and its `.txt`. ⚠ Another version of Authelia may
  need other fields, so reset a password once after each. The subject stays.
- **A mail server with a certificate of your own authority:** put the certificate into a folder in `/data` with `beforeStart`, and set
  `settings: certificates_directory` to that folder.
- **Without `smtp`** the last mail lies in the pod:
  `kubectl exec --namespace login login-authelia-0 -- cat /tmp/notification.txt`

## What this module deploys

| Kind | Name | What |
| --- | --- | --- |
| StatefulSet | `<instance>-authelia` | One pod: `before-start` (with `beforeStart`), then `setup`, then `authelia` |
| PersistentVolumeClaim | `data-<instance>-authelia-0` | The database. It stays when the instance is deleted. |
| ConfigMap | `<instance>-authelia-settings-<hash>` | The settings. Another value makes another one, and with it a new pod. |
| Service | `<instance>-authelia` | Port 80 |
| HTTPRoute | `<instance>-authelia` | Only with `httpRoute` |

It renders no Secret. TLS ends at the gateway: the pod speaks HTTP on port 9091, and the gateway has to set
`X-Forwarded-Proto`.

The pod fits a namespace with the Pod Security level `restricted`: user 1000, no capabilities, a read-only root and no
Kubernetes token.

### What you can rely on

These stay the same in every version 1.x:

- the names above,
- the labels of the pod: `app.kubernetes.io/name: authelia`, `component.opmodel.dev/name: authelia` and
  `module-instance.opmodel.dev/name: <instance>`,
- user and group 1000,
- the database `/data/db.sqlite3` on the volume.

## Update, backup, restore

[DEPLOYMENT_NOTES.md](DEPLOYMENT_NOTES.md) has the steps. Two rules:

- A newer Authelia changes the database, and an older one cannot read it afterwards. Save it before an update.
- A restore needs the database **and** the same `STORAGE_ENCRYPTION_KEY`.

## Limits

- One pod, because SQLite and the volume allow no second one.
- **After a restart of the pod everybody signs in at the login page once more.** Authelia keeps its sign-ins in memory. Services
  that took a sign-in over go on. `settings: session: redis` keeps the sign-ins elsewhere.
- No accounts in a file, no PostgreSQL, no MySQL and no backup job.
