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
When a key is empty, or `secret-key` is `rustfsadmin`, the password that RustFS has from the factory, the
pod stops, and `kubectl logs store-rustfs-0` says why. RustFS wants at least 3 characters for `access-key`
and 8 for `secret-key`.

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

**The admin login works on port 9000 too,** for all that the page can do, also when the page is off or has no
route. So whoever reaches the store can try that password: take a long random one, as above.

## A bucket, and a key that opens only it

An app gets a user of its own and never the admin login.

**On the page:** make the bucket, make a policy with the JSON text below, with the name of the bucket in
place of both `$bucket`, make a user, and give it the policy. The name of the user is the access key,
and its password is the secret key.

**Or in one go:**

```bash
kubectl exec -i --namespace s3 store-rustfs-0 -- sh -s <<'END'
set -e
bucket=photos
name=photos-app

export RC_CONFIG_DIR=$(mktemp -d)
policy=$(mktemp)
login() { jq -rRs 'rtrimstr("\n") | @uri' "/run/rustfs/admin/$1"; }
export RC_HOST_store="http://$(login access-key):$(login secret-key)@127.0.0.1:9000"
if { rc bucket version info "store/$bucket" || rc admin user info store "$name" ||
     rc admin policy info store "$name"; } >/dev/null 2>&1; then
  echo "The bucket $bucket, or a user or policy $name, exists. Nothing was changed." >&2
  exit 1
fi
secret=$(head -c 24 /dev/urandom | base64 | tr '/+' 'ab')
cat > "$policy" <<JSON
{"Version": "2012-10-17", "Statement": [
  {"Effect": "Allow", "Resource": ["arn:aws:s3:::$bucket"],
   "Action": ["s3:ListBucket", "s3:GetBucketLocation", "s3:ListBucketMultipartUploads"]},
  {"Effect": "Allow", "Resource": ["arn:aws:s3:::$bucket/*"],
   "Action": ["s3:GetObject", "s3:PutObject", "s3:DeleteObject", "s3:AbortMultipartUpload", "s3:ListMultipartUploadParts"]}
]}
JSON
rc mb "store/$bucket"
rc admin policy create store "$name" "$policy"
rc admin user add store "$name" "$secret"
rc admin policy attach store "$name" --user "$name"
echo "access key: $name"
echo "secret key: $secret"
END
```

The secret key is shown once. `rc` is the client of RustFS, and the image holds it. The script is for a new
bucket. A further key for a bucket that exists is made on the page.

### A bucket with a lock

A bucket can keep every version of an object for a time. An app can then still delete an object, but the
versions stay. It takes two things: the lock, and a time. **With the lock alone nothing is held back.**

**On the page,** when you make the bucket: switch on `Object Lock` and also `Retention`, and **change the mode
to `GOVERNANCE`.** The page has chosen `COMPLIANCE` and 180 days: nobody can delete early what is written
under that, also when the rule is changed later.

**In the script above,** these two lines take the place of `rc mb "store/$bucket"`:

```bash
rc mb "store/$bucket" --with-lock
rc bucket lock set "store/$bucket" --mode governance --days 30
```

`rc` puts a lock only on a bucket that was made with one. RustFS also takes one for a bucket that exists, by
the S3 call `PutObjectLockConfiguration` after versioning is on. It holds for what is written afterwards.

The admin login can remove a version before its time in the mode `governance`. In the mode `compliance`
nobody can. Old versions go on taking room after their time. The page has lifecycle rules that delete them.

## Configuration

See `#config` in `module.cue`. A required field has no default.

| Field | Default | Effect |
| --- | --- | --- |
| `storage.data.size` | required | Size of the volume. To make it larger, see [DEPLOYMENT_NOTES.md](DEPLOYMENT_NOTES.md). |
| `storage.data.storageClass` | required | Storage class of the volume. It cannot change later. |
| `secretNames.admin` | `<instance>-rustfs-admin` | Name of the Secret with the admin login. |
| `region` | `us-east-1` | The region that the store names when a client asks. It also takes requests signed for another one. |
| `console.enabled` | `true` | The web page and its port 9001. Off, it does not stop the admin login on port 9000. |
| `resources` | unset | Requests and limits of the container. RustFS took about 70 MiB of memory at rest and 350 MiB after a backup of 3 GiB. |
| `image` | RustFS 1.1.0 | `repository`, `tag`, `digest`, `pullPolicy`. **The digest decides:** with a new `tag` alone the old version goes on running. Give its `digest` too, or `digest: ""`. |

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

- One pod and one disk. The disk has to be safe by itself: RustFS keeps no second copy.
- The store is away while the pod is replaced. RustFS gives running requests 10 seconds to end and cuts
  the rest, so the app has to send a longer upload again.
- No buckets, users or keys as values, and no backup job.
