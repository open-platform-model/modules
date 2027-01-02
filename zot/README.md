# zot

[zot](https://zotregistry.dev/), a registry for OCI images and artifacts: container images, OPM and CUE modules,
Helm charts, or any file. One pod, with all data on one volume. On the OPM v2 line
(`opmodel.dev/catalogs/opm@v5` + `opmodel.dev/core@v1`; module path `opmodel.dev/modules/zot@v1`).

- **Default version**: `ghcr.io/project-zot/zot-minimal:v2.1.24`, fixed by digest. The minimal build is the registry
  alone, without a web page, search or a scanner. With `webPage: true` it is the full build of the same version
- **Needs**: the opm CLI and the controller 1.5.0 or later, a Platform that serves catalog 5, and a storage class

## Install

### 1. Make the Secret

It holds a line `<user>:<bcrypt hash>` for each user, under the key `htpasswd`, and must exist in the namespace of
the instance before the apply. Its default name is `<instance>-zot-users`. For an instance `images` in the
namespace `registry`, with the user `publisher`, this asks for the password:

```bash
htpasswd -nB publisher > users    # from the package apache2-utils or httpd-tools
kubectl create secret generic images-zot-users --namespace registry --from-file=htpasswd=users
rm users
```

For one more user, such as one who only fetches, run `htpasswd -nB reader >> users` before the second command.

While the Secret or the key is missing, the pod waits, and `kubectl describe pod` names what is missing.
**A password that is no bcrypt hash lets nobody in, and zot does not say so.** `-B` makes the right one.

### 2. Write the values

```cue
values: {
	storage: data: {size: "20Gi", storageClass: "standard"}
	publishers: ["publisher"]
	anonymousRepositories: ["public/**"]
}
```

Here `publisher` publishes, every other user of the Secret only fetches, and what is under `public/` can be fetched
without a login. Apply them as a `ModuleInstance` of the controller, or with the opm CLI.

### 3. Make it reachable

The Service `images-zot` has the port 5000. The module renders no route. This one is for a gateway that ends TLS:

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata: {name: images, namespace: registry}
spec:
  parentRefs: [{name: example-gateway, namespace: gateway-system, sectionName: https}]
  hostnames: [registry.example.com]
  rules: [{backendRefs: [{name: images-zot, port: 5000}]}]
```

`sectionName` names the listener with TLS. **Without it the registry also answers on plain HTTP, and passwords travel
in clear.** A gateway that cuts long requests or large bodies stops the upload of large layers.

### 4. Publish and fetch

```bash
oras login registry.example.com --username publisher
oras push registry.example.com/tools/hello:1.0.0 ./hello.tar.gz
oras pull registry.example.com/tools/hello:1.0.0
```

### 5. A web page, when you want one

`webPage: true` shows the images at the address of the registry, with a search. Without a login the page and its search
name only what can be fetched without one. Whoever logs in there sees what they can fetch, with the same name and
password.

- **A login on the page needs https:** its cookie is marked for https alone. Without a login the page works on plain HTTP too.
- ⚠ **A login on the page lasts two hours,** also when the user is taken out or gets another password meanwhile. Delete the pod to
  end it: [DEPLOYMENT_NOTES.md](DEPLOYMENT_NOTES.md).
- At the first visit the page asks for a login. "Continue as guest" goes on without one. It stands there
  only when something is open.
- There is no scan for weak spots, and nothing is fetched from outside for the page. A grey bug stands where its result would be.

## Who may do what

| | Without a login | A user of the Secret | A user in `publishers` |
| --- | --- | --- | --- |
| Default | nothing | list, fetch, publish, move a tag | |
| `publishers: [...]` | | only list and fetch | list, fetch, publish, move a tag |
| `anonymousRepositories: [...]` | list and fetch these | the same | the same |
| `anonymousRead: true` | list and fetch all | the same | the same |
| `allowDelete: true` | | whoever can publish can delete too | delete too |

- **What is open is decided by the name of the repository.** With `"public/**"` that is `public/hello`, `public/a/b` and
  a repository called just `public`. `"public/*"` opens one level only. All others stay closed.
  A pattern has at least three characters, or is `"**"` for all. `**` stands alone between slashes, as in `"public/**"`.
- A user who publishes does so in all repositories, also in the open ones.
- A name in `publishers` that is not in the Secret has no effect, and zot does not say so. Large and small letters count.
- ⚠ **Whoever can publish can also move a tag to something else, and some time later zot deletes what has no tag any
  more.** After that nobody gets it, also not by its digest. So give each version a tag of its own, and never use one twice.

## Configuration

See `#config` in `module.cue`. A required field has no default.

| Field | Default | Effect |
| --- | --- | --- |
| `storage.data.size` | required | Size of the volume. To make it larger, see [DEPLOYMENT_NOTES.md](DEPLOYMENT_NOTES.md). |
| `storage.data.storageClass` | required | Storage class of the volume. It cannot change later. |
| `secretNames.users` | `<instance>-zot-users` | Name of the Secret with the users. |
| `anonymousRead` | `false` | Everybody who reaches the registry can list and fetch everything. |
| `anonymousRepositories` | unset | Patterns such as `"public/**"`: everybody who reaches the registry can list and fetch these. |
| `publishers` | unset | The users who can publish, at least one. All others can only fetch. Unset: every user can publish. |
| `allowDelete` | `false` | Whoever can publish can delete. Without it the registry only grows. |
| `requestTimeout` | unset | The time that one request may take, such as `"15m"`, up to four digits and `s`, `m` or `h`. Unset: zot cuts off every layer that takes longer than 60 seconds to send or fetch. |
| `webPage` | `false` | A web page to look through the images and search them. It changes the image to the full build. |
| `freshDatabases` | `false` | At every start of the pod, takes zot's own databases away. For a volume that is backed up: [DEPLOYMENT_NOTES.md](DEPLOYMENT_NOTES.md). |
| `initImage` | busybox 1.37 | `repository`, `tag`, `digest`, `pullPolicy` of the image for that step. It needs `rm`. ⚠ It comes from Docker Hub, and with `freshDatabases` the pod does not start without it. Name a copy of your own if you have one. |
| `resources` | unset | Requests and limits of the container. zot took about 30 MiB of memory at rest, and about 70 with `webPage`. Unset, nothing limits it. |
| `image` | zot 2.1.24, minimal, or full with `webPage` | `repository`, `tag`, `digest`, `pullPolicy`. **The digest decides:** with a new `tag` alone the old version goes on running. Give its `digest` too, or `digest: ""`. |

## What this module deploys

| Kind | Name | What |
| --- | --- | --- |
| StatefulSet | `<instance>-zot` | One pod |
| PersistentVolumeClaim | `data-<instance>-zot-0` | Everything that was published. It stays when the instance is deleted. |
| Service | `<instance>-zot` | Port `http` (5000) |
| ConfigMap | `<instance>-zot-settings-<hash>` | The settings of zot. No password |

It renders no Secret. The pod fits a namespace with the Pod Security level `restricted`: user 10001, no
capabilities, a read-only root and no Kubernetes token.

### What you can rely on

These stay the same in every version 1.x:

- the names and the port above, except the hash,
- the labels of the pod: `app.kubernetes.io/name: zot`, `component.opmodel.dev/name: zot` and
  `module-instance.opmodel.dev/name: <instance>`,
- user and group 10001,
- the volume at `/var/lib/registry`, in the layout of OCI, one folder for each repository.

`/readyz` on port 5000 answers 200 without a login while the registry works.

## Limits

- **Without `requestTimeout` a layer has 60 seconds to go in or out.** On a line of 10 Mbit/s that is about 75 MB. Set it when somebody
  publishes or fetches over a slow line, and not longer than needed: each request that is held open costs memory, also without a login.
  250 downloads at once stopped zot with a limit of 512 MiB, also with the 60 seconds.
- An image has to be in as a whole within an hour. zot takes away what belongs to no image for that long.
- One pod and one disk. The registry is away for some seconds while the pod is replaced.
- No rights for one user in one repository alone, no mirror of another registry, no storage in S3, and no backup job.
