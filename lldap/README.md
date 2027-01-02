# lldap

[LLDAP](https://github.com/lldap/lldap): the accounts of people, their groups and passwords, with a page to manage
them. Other programs ask it over LDAP. One pod, with an SQLite database on one volume. On the OPM v2 line
(`opmodel.dev/catalogs/opm@v5` + `opmodel.dev/core@v1`; module path `opmodel.dev/modules/lldap@v1`).

- **Default version**: `lldap/lldap:v0.6.4`, fixed by digest
- **Needs**: the opm CLI and the controller 1.5.0 or later, a Platform that serves catalog 5, and a storage class
- **Fits together with** the module `authelia`, which makes a login page out of these accounts

## Install

### 1. Make the Secret

It must exist in the namespace of the instance before the apply. Its default name is `<instance>-lldap`. These
commands make it for an instance `people` in the namespace `people`, with one program called `login`:

```bash
kubectl create secret generic people-lldap --namespace people \
  --from-literal=JWT_SECRET="$(openssl rand -hex 32)" \
  --from-literal=KEY_SEED="$(openssl rand -hex 32)" \
  --from-literal=ADMIN_PASSWORD="$(openssl rand -base64 18)" \
  --from-literal=PROGRAM_login="$(openssl rand -hex 32)"
```

| Key | What it is |
| --- | --- |
| `JWT_SECRET` | Signs the sign-ins at the page. 32 characters or more. |
| `KEY_SEED` | Every password is stored with a key made from it. 32 characters or more. **Keep a copy: with another one, LLDAP does not start with the old database.** |
| `ADMIN_PASSWORD` | The password of `admin` at the page. 8 characters or more. It is set at each start, so a change on the page lasts until the next start. |
| `PROGRAM_<name>` | The password of each entry in `programs`. 8 characters or more. |

While the Secret or a key is missing, the pod does not start, and `kubectl describe pod --namespace people people-lldap-0`
names the key. When a key is empty or too short, `setup` stops, and
`kubectl logs --namespace people people-lldap-0 -c setup` names it. A changed key counts from the next pod on.

### 2. Write the values

```cue
values: {
	hostname: "accounts.example.com"
	baseDN:   "dc=example,dc=com"
	storage: data: storageClass: "standard"
	groups: ["chat", "admin-pages"]
	programs: login: role: "set-passwords"
	httpRoute: gatewayRef: {name: "example-gateway", namespace: "gateway-system"}
}
```

Apply them as a `ModuleInstance` of the controller, or with the opm CLI.

### 3. Add people

Open `https://accounts.example.com/` and sign in as `admin` with `ADMIN_PASSWORD`. Make an account for each person, and
add it to groups. A new account is in no group.

**Let only administrators reach this page.** Everybody with an account can sign in there and change their own mail
address, also to the one of somebody else. A service that finds its accounts by the mail address then opens the wrong
one.

**Put no person into the group `lldap_admin`** when a login page sets forgotten passwords: LLDAP lets no program set the
password of its administrators. Sign in as `admin` for that work.

## Configuration

See `#config` in `module.cue`. A required field has no default.

| Field | Default | Effect |
| --- | --- | --- |
| `hostname` | required | Host name of the page with the accounts. |
| `baseDN` | required | The root of the directory, such as `dc=example,dc=com`. |
| `storage.data.storageClass` | required | Storage class of the volume. It cannot change later. |
| `storage.data.size` | `1Gi` | Size of the volume. To make it larger, see [DEPLOYMENT_NOTES.md](DEPLOYMENT_NOTES.md). |
| `secretName` | `<instance>-lldap` | Name of the Secret. |
| `groups` | `[]` | Groups that are made at the start when they are missing. A group that is taken away here stays in LLDAP, with everybody in it. |
| `programs` | `{}` | Accounts for programs, by name. See [below](#programs-that-ask-lldap). |
| `httpRoute` | unset | Gateway API HTTPRoute for the page: `hostnames` (default: `hostname`) and `gatewayRef`. Without `gatewayRef` the route belongs to no gateway. |
| `beforeStart.script` | unset | Shell script that runs with `sh -e` in `/data` before anything touches the database. It runs at every start and does not see the Secret. When it fails, LLDAP does not start. |
| `resources` | unset | Requests and limits of each container of the pod. LLDAP takes about 10 MiB of memory. |
| `image` | LLDAP 0.6.4 | `repository`, `tag`, `digest`, `pullPolicy`. The default digest belongs to the default tag: with another `tag`, set its `digest` too to keep it fixed. |

### Programs that ask LLDAP

Each entry of `programs` gets an account with the password `PROGRAM_<name>` of the Secret.

| `role` | What it may do |
| --- | --- |
| `read` | See people and groups |
| `set-passwords` | That, and set the password of everybody who is not in `lldap_admin` |

A program asks with these values:

| What | Value |
| --- | --- |
| Address | `ldap://<instance>-lldap.<namespace>.svc:3890` |
| Name of the account | `uid=<name>,ou=people,<baseDN>` |
| People | below `ou=people,<baseDN>` |
| Groups | below `ou=groups,<baseDN>` |

LDAP is not encrypted, and every pod of the cluster that reaches the Service can try a password. An account of a person
with the same name as a program stops the start: it is never taken over. An entry that is taken away here leaves its
account in LLDAP. Delete that on the page.

## What this module deploys

| Kind | Name | What |
| --- | --- | --- |
| StatefulSet | `<instance>-lldap` | One pod: `before-start` (with `beforeStart`), then `setup`, then `lldap` |
| PersistentVolumeClaim | `data-<instance>-lldap-0` | The database. It stays when the instance is deleted. |
| Service | `<instance>-lldap` | Port 80 for the page, 3890 for LDAP |
| HTTPRoute | `<instance>-lldap` | Only with `httpRoute` |

It renders no Secret. TLS ends at the gateway: the pod speaks HTTP on port 17170.

The pod fits a namespace with the Pod Security level `restricted`: user 1000, no capabilities, a read-only root and no
Kubernetes token.

### What you can rely on

These stay the same in every version 1.x:

- the names above,
- the labels of the pod: `app.kubernetes.io/name: lldap`, `component.opmodel.dev/name: lldap` and
  `module-instance.opmodel.dev/name: <instance>`,
- user and group 1000,
- the database `/data/users.db` on the volume.

## Update, backup, restore

[DEPLOYMENT_NOTES.md](DEPLOYMENT_NOTES.md) has the steps. Two rules:

- A newer LLDAP changes the database. Save it before an update.
- A restore needs the database **and** the same `KEY_SEED`.

## Limits

- One pod, because SQLite and the volume allow no second one. While it is replaced, nobody signs in anew.
- No PostgreSQL, no MySQL, no LDAPS, no mail from LLDAP and no backup job.
