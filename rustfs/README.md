# rustfs

[RustFS](https://rustfs.com/), an S3 object store with a web page for buckets, users and keys. One pod,
with all data on one volume. On the OPM v2 line (`opmodel.dev/catalogs/opm@v5` + `opmodel.dev/core@v1`;
module path `opmodel.dev/modules/rustfs@v1`).

- **Default version**: `rustfs/rustfs:1.1.0`, fixed by digest
- **Needs**: the opm CLI and the controller 1.5.0 or later, a Platform that serves catalog 5, and a
  storage class for block storage

## Before you begin: the disk

- **Never NFS.** RustFS warns of lost writes and locking problems on it. Take a class that gives a block
  device. The module cannot check that.
- **XFS** is what RustFS recommends and tests with. Many classes take it as the parameter
  `csi.storage.k8s.io/fstype: xfs`.
- With `reclaimPolicy: Retain` the disk also stays when somebody deletes the claim or the namespace.

## Install

### 1. Make the Secret

It holds the admin login and must exist in the namespace of the instance before the apply. Its default
name is `<instance>-rustfs-admin`. For an instance `store` in the namespace `s3`:

```bash
kubectl create secret generic store-rustfs-admin --namespace s3 \
  --from-literal=access-key=admin \
  --from-literal=secret-key="$(openssl rand -hex 24)"
```

While the Secret or a key is missing, the pod waits, and `kubectl describe pod` names what is missing.
When a key is empty, RustFS stops, and `kubectl logs store-rustfs-0` names it. So the store never falls
back to `rustfsadmin`, the name and password that RustFS has from the factory. Do not write that one into
the Secret.

### 2. Write the values

```cue
values: storage: data: {size: "100Gi", storageClass: "block-xfs"}
```

Apply them as a `ModuleInstance` of the controller, or with the opm CLI.

### 3. Make it reachable

The Service `store-rustfs` has the port 9000 for S3 and 9001 for the page. The module renders no route,
because the two need a name each. These are for a gateway that ends TLS:

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata: {name: store-s3, namespace: s3}
spec:
  parentRefs: [{name: example-gateway, namespace: gateway-system, sectionName: https}]
  hostnames: [s3.example.com]
  rules: [{backendRefs: [{name: store-rustfs, port: 9000}]}]
---
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata: {name: store-console, namespace: s3}
spec:
  parentRefs: [{name: example-gateway, namespace: gateway-system, sectionName: https}]
  hostnames: [s3-admin.example.com]
  rules: [{backendRefs: [{name: store-rustfs, port: 9001}]}]
```

`sectionName` names the listener with TLS. Without it the store also answers on plain HTTP. S3 clients
sign the host name, so the gateway must pass it on unchanged. Clients use the path style:
`https://s3.example.com/<bucket>`.

## A bucket, and a key that opens only it

An app gets a user of its own and never the admin login. On the page: make the bucket, make a policy
with the text below, make a user, and give it the policy. Or in one go:

```bash
kubectl exec -i --namespace s3 store-rustfs-0 -- sh -s <<'END'
set -e
bucket=photos
name=photos-app

export RC_CONFIG_DIR=/tmp/rc
login() { jq -rRs 'rtrimstr("\n") | @uri' "/run/rustfs/admin/$1"; }
export RC_HOST_store="http://$(login access-key):$(login secret-key)@127.0.0.1:9000"
secret=$(head -c 24 /dev/urandom | base64 | tr '/+' 'ab')
cat > /tmp/policy.json <<JSON
{"Version": "2012-10-17", "Statement": [
  {"Effect": "Allow", "Resource": ["arn:aws:s3:::$bucket"],
   "Action": ["s3:ListBucket", "s3:GetBucketLocation", "s3:ListBucketMultipartUploads"]},
  {"Effect": "Allow", "Resource": ["arn:aws:s3:::$bucket/*"],
   "Action": ["s3:GetObject", "s3:PutObject", "s3:DeleteObject", "s3:AbortMultipartUpload", "s3:ListMultipartUploadParts"]}
]}
JSON
rc mb "store/$bucket"
rc admin policy create store "$name" /tmp/policy.json
rc admin user add store "$name" "$secret"
rc admin policy attach store "$name" --user "$name"
echo "access key: $name"
echo "secret key: $secret"
END
```

The secret key is shown once. `rc` is the client of RustFS, and the image holds it.

### A bucket with a lock

A bucket can keep every version of an object for a time. An app can then still delete an object, but the
versions stay. The lock can only be switched on when the bucket is made: on the page, or with
`rc mb store/<bucket> --with-lock` in place of the line above, and then:

```bash
rc bucket lock set "store/$bucket" --mode governance --days 30
```

The admin login can remove a version before its time in the mode `governance`. In the mode `compliance`
nobody can. Old versions take room until something deletes them after their time.

## Configuration

See `#config` in `module.cue`. A required field has no default.

| Field | Default | Effect |
| --- | --- | --- |
| `storage.data.size` | required | Size of the volume. To make it larger, see [DEPLOYMENT_NOTES.md](DEPLOYMENT_NOTES.md). |
| `storage.data.storageClass` | required | Storage class of the volume. It cannot change later. |
| `secretNames.admin` | `<instance>-rustfs-admin` | Name of the Secret with the admin login. |
| `region` | `us-east-1` | The region that the store names when a client asks. It also takes requests signed for another one. |
| `console.enabled` | `true` | The web page and its port 9001. |
| `resources` | unset | Requests and limits of the container. RustFS took about 70 MiB of memory at rest and 350 MiB after a backup of 3 GiB. |
| `image` | RustFS 1.1.0 | `repository`, `tag`, `digest`, `pullPolicy`. |

RustFS asks `version.rustfs.com` for a newer version at each start. The module switches that off, and
nothing leaves the pod by itself.

## What this module deploys

| Kind | Name | What |
| --- | --- | --- |
| StatefulSet | `<instance>-rustfs` | One pod |
| PersistentVolumeClaim | `data-<instance>-rustfs-0` | All data, with the users and keys. It stays when the instance is deleted. |
| Service | `<instance>-rustfs` | Ports `s3` (9000) and `console` (9001) |

It renders no Secret. The pod fits a namespace with the Pod Security level `restricted`: user 10001, no
capabilities, a read-only root and no Kubernetes token.

### What you can rely on

These stay the same in every version 1.x:

- the names and ports above,
- the labels of the pod: `app.kubernetes.io/name: rustfs`, `component.opmodel.dev/name: rustfs` and
  `module-instance.opmodel.dev/name: <instance>`,
- user and group 10001,
- the volume at `/data`.

`/health/ready` on port 9000 answers 200 without a login while the store works.

## Update, larger disk, rescue

[DEPLOYMENT_NOTES.md](DEPLOYMENT_NOTES.md) has the steps.

## Limits

- One pod and one disk. The store is away while the pod is replaced, and the disk has to be safe by
  itself: RustFS keeps no second copy.
- No buckets, users or keys as values, and no backup job.
