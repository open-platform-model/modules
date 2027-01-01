# forgejo

Self-hosted [Forgejo](https://forgejo.org/), a git forge: repositories, issues, pull requests and
wikis. One pod, with an SQLite database and all data on one volume. On the OPM v2 line
(`opmodel.dev/catalogs/opm@v5` + `opmodel.dev/core@v1`; module path
`opmodel.dev/modules/forgejo@v1`).

- **Default version**: `codeberg.org/forgejo/forgejo:15.0.15-rootless`, fixed by digest (Forgejo 15 is
  the line with long-term support)
- **Needs**: the opm CLI and the controller 1.5.0 or later, a Platform that serves catalog 5, and a
  storage class

## Install

### 1. Make the Secret

It must exist in the namespace of the instance before the apply. Its default name is
`<instance>-forgejo`. These commands make it for an instance `forge` in the namespace `git`:

```bash
image=codeberg.org/forgejo/forgejo:15.0.15-rootless
make() { docker run --rm --entrypoint forgejo "$image" generate secret "$1"; }

kubectl create secret generic forge-forgejo --namespace git \
  --from-literal=SECRET_KEY="$(make SECRET_KEY)" \
  --from-literal=INTERNAL_TOKEN="$(make INTERNAL_TOKEN)" \
  --from-literal=JWT_SECRET="$(make JWT_SECRET)" \
  --from-literal=LFS_JWT_SECRET="$(make LFS_JWT_SECRET)" \
  --from-literal=ADMIN_PASSWORD="$(openssl rand -base64 18)"
```

| Key | What it is |
| --- | --- |
| `SECRET_KEY` | Encrypts what Forgejo stores in the database, such as second factors. Keep a copy: a restored volume needs the same one. |
| `INTERNAL_TOKEN` | Between the parts of Forgejo. |
| `JWT_SECRET` | Signs the tokens of OAuth2 and OpenID Connect. |
| `LFS_JWT_SECRET` | Signs the tokens of Git LFS. |
| `ADMIN_PASSWORD` | Only with `admin`. The password for the first login, 8 characters or more. |
| `SSH_HOST_KEY` | Only with `ssh`. The private key by which a computer recognizes the forge. See [Git over SSH](#git-over-ssh). |

While the Secret or a key is missing, the pod does not start, and
`kubectl describe pod --namespace git forge-forgejo-0` names the key. When a key is empty or not one that Forgejo
takes, or the password is too short, `setup` stops, and `kubectl logs --namespace git forge-forgejo-0 -c setup`
names it. A changed key counts from the next pod on.

### 2. Write the values

```cue
values: {
	hostname: "git.example.com"
	admin: {username: "alice", email: "alice@example.com"}
	storage: data: {size: "10Gi", storageClass: "standard"}
	httpRoute: gatewayRef: {name: "example-gateway", namespace: "gateway-system"}
}
```

Apply them as a `ModuleInstance` of the controller, or with the opm CLI.

### 3. Log in

This shows the password:

```bash
kubectl get secret forge-forgejo --namespace git -o jsonpath='{.data.ADMIN_PASSWORD}' | base64 -d
```

Open `https://git.example.com/` and log in as `alice` with it. Forgejo asks for a new password. Take another
one: Forgejo accepts the old one again. From then on the one in the Secret opens nothing, and a change of it
does nothing. The key `ADMIN_PASSWORD` has to stay in the Secret as long as `admin` is set, or the next
pod does not start.

The module makes this account only while the forge has no account at all. Without `admin` it makes
none. Then make one in the pod:

```bash
kubectl exec --namespace git forge-forgejo-0 -- \
  forgejo admin user create --admin --username alice --email alice@example.com --random-password
```

**Do that before you open sign-up.** The first account that signs up on an empty forge gets admin rights,
whoever it is.

## Closed by default

| What | Default | Open it with |
| --- | --- | --- |
| Pages and API without a login | off | `settings: service: REQUIRE_SIGNIN_VIEW: false` |
| Sign-up | off | `settings: service: DISABLE_REGISTRATION: false`. **On a forge without an account, the first stranger becomes its administrator.** |
| Git over SSH | off | `ssh: {}`, and [a key in the Secret](#git-over-ssh) |
| Actions | off | `settings: actions: ENABLED: true`. The module brings no runner. |
| Packages and container images | off | `settings: packages: ENABLED: true` |
| Git LFS | off | `settings: server: LFS_START_SERVER: true` |
| `/metrics` | off | `settings: metrics: ENABLED: true`. **Everybody who reaches the page can then read it.** |

Without a login, a visitor sees the welcome page and the login page, with the name of the forge and
the version of Forgejo. Forgejo also answers whether an account of a given name exists, and shows its
picture. Repositories, profiles and the API need a login.

## Configuration

See `#config` in `module.cue`. A required field has no default.

| Field | Default | Effect |
| --- | --- | --- |
| `hostname` | required | Host name of the forge. The web address `https://<hostname>/`, the name in the SSH clone address and the route follow from it. |
| `storage.data.storageClass` | required | Storage class of the volume. It cannot change later. |
| `storage.data.size` | `10Gi` | Size of the volume. To make it larger, see [DEPLOYMENT_NOTES.md](DEPLOYMENT_NOTES.md). |
| `secretName` | `<instance>-forgejo` | Name of the Secret. |
| `admin` | unset | `username` and `email` of the first account, with admin rights. Forgejo keeps some names for itself, such as `admin`. |
| `ssh` | unset | `ssh: {}` switches git over SSH on. The Secret then needs `SSH_HOST_KEY`. `ssh.port` (default `22`) is the port of the Service, and of the clone address. |
| `httpRoute` | unset | Gateway API HTTPRoute for the web pages and git over HTTPS: `hostnames` (default: `hostname`) and `gatewayRef`. Without `gatewayRef` the route belongs to no gateway. It asks the gateway for no time limit, so that a large clone or push does not break off. |
| `beforeStart.script` | unset | Shell script that runs before anything touches the database. See [below](#a-script-before-the-start). |
| `resources` | unset | Requests and limits of each container of the pod. An idle forge takes about 120 MiB of memory. |
| `image` | Forgejo 15.0.15, rootless | `repository`, `tag`, `digest`, `pullPolicy`. The module needs a rootless image. The default digest belongs to the default tag: with another `tag`, set its `digest` too to keep it fixed. |
| `settings` | see above | Every other setting of Forgejo. |

### Settings by Forgejo's own names

`settings` takes the sections and keys of
[Forgejo's configuration](https://forgejo.org/docs/v15.0/admin/config-cheat-sheet/). The section `""`
holds the settings above the first section.

```cue
settings: {
	"": APP_NAME: "Example forge"
	repository: DEFAULT_PRIVATE: "private"
	"repository.pull-request": WORK_IN_PROGRESS_PREFIXES: "WIP:,DRAFT:"
	server: ROOT_URL: "http://git.example.com/" // a gateway without TLS
}
```

- **A misspelled name does nothing, and nobody reports it.** This shows one section as Forgejo reads
  it: `kubectl exec --namespace git forge-forgejo-0 -- sed -n '/^\[service\]/,/^\[/p' /etc/forgejo/app.ini`. The
  sections `security`, `server` and `oauth2` hold the keys of the Secret, so do not print those.
- **Write no password into `settings`.** The values are stored in the cluster in clear.
- **An address below a path,** such as `https://example.com/git/`, needs an HTTPRoute of your own that takes
  the path away before it reaches the Service. Set `ROOT_URL`, and leave `httpRoute` out.
- **Three settings bring a private key onto the volume,** where each copy of the volume holds it. By default
  none is there.
  - `oauth2: JWT_SIGNING_ALGORITHM: "RS256"`, or another one that does not begin with `HS`. Some programs that
    log in with this forge (OpenID Connect) accept only RS256. Who has the key, in `jwt/private.pem`, can act as
    an account that uses such a login.
  - `packages: ENABLED: true`, once somebody uses the registry for Debian, RPM, Alpine or Arch. Who has the key,
    in the database, can sign packages as their owner. Container images need none.
  - `federation: ENABLED: true`. Who has the key, in the database, can speak to other forges as an account of this one.
- The module sets some settings itself and refuses them here: the section `database`, the four keys of
  the Secret, `INSTALL_LOCK`, `HTTP_PORT`, `SSH_LISTEN_PORT`, `SSH_SERVER_HOST_KEYS`, `START_SSH_SERVER` and
  `DISABLE_SSH`. The error says what to do instead.

### Git over SSH

The forge needs a key by which a computer recognizes it. These commands make one, without a passphrase, and
add it to the Secret:

```bash
ssh-keygen -q -t ed25519 -N "" -C "" -f ssh_host_key
kubectl patch secret forge-forgejo --namespace git \
  --patch "{\"data\":{\"SSH_HOST_KEY\":\"$(base64 < ssh_host_key | tr -d '\n')\"}}"
```

Then set `ssh: {}` and apply. The key stays the same for as long as it is in the Secret, also after a restore.
While it is missing, the pod does not start. When it is not a key, `setup` stops and says so. Keep the file
`ssh_host_key` as safe as the Secret, or delete it.

At the first connection `ssh` asks whether the fingerprint is right. The log of `setup` shows it, and the
public half of the key:

```bash
kubectl logs --namespace git forge-forgejo-0 -c setup | grep "SSH key"
```

An HTTPRoute carries no SSH. The Service has the port `ssh.port`, and something in front has to lead
to it. When the port or the name in front differs, set the clone address:

```cue
ssh: {}
settings: server: {SSH_DOMAIN: "ssh.example.com", SSH_PORT: 2222}
```

For a Service of another kind, such as a load balancer, make your own with the labels
[below](#what-you-can-rely-on) and the target port 2222.

### A script before the start

`beforeStart.script` runs with `sh -e` in `/var/lib/gitea`, with the image and the user of Forgejo. It
does not see the Secret. When it fails, Forgejo does not start. **It runs at every start of the pod**, so
it has to look for its own reason to act. See [Put a backup back](DEPLOYMENT_NOTES.md#put-a-backup-back).

## What this module deploys

| Kind | Name | What |
| --- | --- | --- |
| StatefulSet | `<instance>-forgejo` | One pod: `before-start` (with `beforeStart`), then `setup`, then `forgejo` |
| PersistentVolumeClaim | `data-<instance>-forgejo-0` | All data. It stays when the instance is deleted. |
| Service | `<instance>-forgejo` | Port 80, and `ssh.port` with `ssh` |
| HTTPRoute | `<instance>-forgejo` | Only with `httpRoute` |

It renders no Secret. TLS ends at the gateway: the pod speaks HTTP on port 3000.

The pod fits a namespace with the Pod Security level `restricted`: user 1000, no capabilities, a
read-only root and no Kubernetes token.

### What you can rely on

These stay the same in every version 1.x:

- the names above,
- the labels of the pod: `app.kubernetes.io/name: forgejo`, `component.opmodel.dev/name: forgejo` and
  `module-instance.opmodel.dev/name: <instance>`,
- user and group 1000,
- the volume at `/var/lib/gitea`, with the database in `data/gitea.db` and the repositories in
  `git/repositories`.

## Update, backup, restore

[DEPLOYMENT_NOTES.md](DEPLOYMENT_NOTES.md) has the steps, and what to do when the pod does not start.
Two rules:

- A newer Forgejo changes the database, and an older one cannot read it afterwards. Save the volume
  before an update.
- A restore needs the volume **and** the Secret.

## Limits

- One pod, because SQLite and the volume allow no second one. The page is away while the pod is
  replaced. Afterwards everybody who did not tick "Remember this device" has to log in again.
  `settings: session: PROVIDER: "file"` keeps the sessions on the volume.
- No PostgreSQL, no MySQL, no runner for Actions and no backup job.
