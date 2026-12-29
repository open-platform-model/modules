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
| `JWT_SECRET` | Signs the tokens of OAuth2. |
| `LFS_JWT_SECRET` | Signs the tokens of Git LFS. |
| `ADMIN_PASSWORD` | Only with `admin`. The password for the first login, 8 characters or more. |

While the Secret or a key is missing, the pod does not start, and `kubectl describe pod` names the key.
When a key is empty, `setup` stops, and `kubectl logs forge-forgejo-0 -c setup` names it.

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

Open `https://git.example.com/` and log in as `alice` with `ADMIN_PASSWORD`. Forgejo asks for a new
password. From then on the one in the Secret opens nothing, and a change of it does nothing.

The module makes this account only while the forge has no account at all. Without `admin` it makes
none. Then make one in the pod:

```bash
kubectl exec --namespace git forge-forgejo-0 -- \
  forgejo admin user create --admin --username alice --email alice@example.com --random-password
```

## Closed by default

| What | Default | Open it with |
| --- | --- | --- |
| Pages and API without a login | off | `settings: service: REQUIRE_SIGNIN_VIEW: false` |
| Sign-up | off | `settings: service: DISABLE_REGISTRATION: false` |
| Git over SSH | off | `ssh: {}` |
| Actions | off | `settings: actions: ENABLED: true`. The module brings no runner. |
| Packages and container images | off | `settings: packages: ENABLED: true` |
| `/metrics` | off | `settings: metrics: ENABLED: true`. **Everybody who reaches the page can then read it.** |

Without a login, a visitor sees the welcome page and the login page, with the name of the forge and
the version of Forgejo, and nothing of what is in it.

## Configuration

See `#config` in `module.cue`. A required field has no default.

| Field | Default | Effect |
| --- | --- | --- |
| `hostname` | required | Host name of the forge. The web address `https://<hostname>/`, the name in the SSH clone address and the route follow from it. |
| `storage.data.storageClass` | required | Storage class of the volume. It cannot change later. |
| `storage.data.size` | `10Gi` | Size of the volume. To make it larger, see [DEPLOYMENT_NOTES.md](DEPLOYMENT_NOTES.md). |
| `secretName` | `<instance>-forgejo` | Name of the Secret. |
| `admin` | unset | `username` and `email` of the first account, with admin rights. |
| `ssh` | unset | `ssh: {}` switches git over SSH on. `ssh.port` (default `22`) is the port of the Service, and of the clone address. |
| `httpRoute` | unset | Gateway API HTTPRoute for the web pages: `hostnames` (default: `hostname`) and an optional `gatewayRef`. |
| `beforeStart.script` | unset | Shell script that runs before anything touches the database. See [below](#a-script-before-the-start). |
| `resources` | unset | Requests and limits of the container. An idle forge takes about 120 MiB of memory. |
| `image` | Forgejo 15.0.15, rootless | `repository`, `tag`, `digest`, `pullPolicy`. The module needs the rootless image. |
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
  it: `kubectl exec forge-forgejo-0 -- sed -n '/^\[service\]/,/^\[/p' /etc/forgejo/app.ini`. The
  sections `security`, `server` and `oauth2` hold the keys of the Secret, so do not print those.
- **Write no password into `settings`.** The values are stored in the cluster in clear.
- The module sets some settings itself and refuses them here: the section `database`, the four keys of
  the Secret, `INSTALL_LOCK`, `HTTP_PORT`, `SSH_LISTEN_PORT`, `START_SSH_SERVER` and `DISABLE_SSH`. The error
  says what to use instead.

### Git over SSH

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
does not see the Secret. When it fails, Forgejo does not start. **It runs at every start**, so it has to
look for its own reason to act. See [Put a backup back](DEPLOYMENT_NOTES.md#put-a-backup-back).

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
  replaced.
- No PostgreSQL, no MySQL, no runner for Actions and no backup job.
