# rustfs deployment notes

## Names that never change

They are fixed by the first version. A later one that changes them cuts an instance off from its data.

| What | Name |
| --- | --- |
| Claim | `data-<instance>-rustfs-0` (volume `data`, component `rustfs`) |
| Path of the volume in the pod | `/data` |

- A renamed instance or component starts with a new, empty claim, **and nothing reports it.** The old claim
  stays with its data.
- A renamed volume is refused, because Kubernetes never changes a claim template.
- RustFS writes the path of its disk into the data. At another path it does not start and says
  `cannot simultaneously add new pools and remove existing pools`.

## What the disk needs

- A block device, never NFS. XFS is what RustFS recommends.
- User and group 10001 have to be able to write. Kubernetes sees to that by `fsGroup`.
- With millions of objects a start can take long, because Kubernetes goes through every file for the
  group. A CSI driver with `fsGroupPolicy: None` leaves that out. Then the top folder of the volume has to
  belong to 10001 by other means.

## The Secret

| Slot | Default name | Keys | Read by |
| --- | --- | --- | --- |
| `secretNames.admin` | `<instance>-rustfs-admin` | `access-key`, `secret-key` | the container `rustfs`, as files in `/run/rustfs/admin` |

The keys are files and not variables by `envFrom`, because a missing key then stops the pod. RustFS starts with the
login from the factory when it finds none.

## When the pod does not start

| What you see | Why, and what to do |
| --- | --- |
| `ContainerCreating`, and an event `secret "..." not found` or `references non-existent secret key` | The Secret or a key in it is missing. Add it, and the pod goes on by itself. |
| The log says that a key is empty, too short, or the one from the factory | Correct the Secret. The pod goes on by itself after a while, or at once when you delete it. |
| `cannot simultaneously add new pools and remove existing pools` | The data were made at another path than `/data`. |

The steps below are for an instance `store` in the namespace `s3`, with the claim
`data-store-rustfs-0`.

## Change the admin login

Change the Secret and delete the pod. The login is read at each start and is not kept on the volume.

## Update RustFS

A new version of the module can bring a newer RustFS. Take a snapshot of the volume before such an
update: the way back is that snapshot, with the older version of the module.

## Grow the volume

The storage class has to allow it. Kubernetes refuses a changed claim template, so an apply with
another `storage.data.size` fails until the StatefulSet is made anew. The claim, its data and the running
pod stay.

1. `kubectl patch pvc data-store-rustfs-0 --namespace s3 --patch '{"spec":{"resources":{"requests":{"storage":"200Gi"}}}}'`
2. Set `storage.data.size: "200Gi"` and apply. OPM refuses it and changes nothing.
3. `kubectl delete statefulset store-rustfs --namespace s3 --cascade=orphan`
4. Apply once more. The controller does that by itself.

## Copies of the disk

A snapshot of the whole volume is a good copy, also in the middle of a write: what was stored before it
is there afterwards. A copy of single files, taken while RustFS runs, is not.

## Read the data without a cluster

On any Linux computer with Docker, with the disk or a copy of it mounted at `/mnt/store`:

```bash
docker run --rm --name store --publish 127.0.0.1:9000:9000 --publish 127.0.0.1:9001:9001 \
  --volume /mnt/store:/data \
  --env RUSTFS_ACCESS_KEY=admin --env RUSTFS_SECRET_KEY="$(openssl rand -hex 24 | tee /dev/stderr)" \
  --env RUSTFS_CHECK_UPDATE=false \
  rustfs/rustfs:1.1.0
```

- The path behind the colon has to be `/data`.
- The files have to belong to user and group 10001 (`File access denied` in the log), and the disk has to
  be writable (`Read-only file system`).
- Take the version of RustFS that wrote the data, or a newer one.
- The admin login may be a new one. The keys of the apps are on the disk and go on working.
- A copy of an XFS disk that is mounted beside the original needs the mount option `nouuid`.
