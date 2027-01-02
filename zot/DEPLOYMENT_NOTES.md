# zot deployment notes

## Names that never change

They are fixed by the first version. A later one that changes them cuts an instance off from its data.

| What | Name |
| --- | --- |
| Claim | `data-<instance>-zot-0` (volume `data`, component `zot`) |
| Path of the volume in the pod | `/var/lib/registry` |

- A renamed instance or component starts with a new, empty claim, **and nothing reports it.** The old claim
  stays with its data.
- A renamed volume is refused, because Kubernetes never changes a claim template.

## The Secret

| Slot | Default name | Keys | Read by |
| --- | --- | --- | --- |
| `secretNames.users` | `<instance>-zot-users` | `htpasswd` | the container `zot`, as a file in `/run/zot/users` |

The steps below are for an instance `images` in the namespace `registry`, with the claim `data-images-zot-0`.

## When something is wrong

| What you see | Why, and what to do |
| --- | --- |
| `ContainerCreating`, and an event `secret "..." not found` or `references non-existent secret key` | The Secret or its key is missing. Add it, and the pod goes on by itself. |
| A user logs in and cannot publish (403) | `publishers` is set, and the name is not in it exactly as it stands in the Secret. |
| An image without a login is refused (401) | No pattern in `anonymousRepositories` fits the name of its repository. |
| The registry runs and refuses every login | The Secret is empty, or a password in it is no bcrypt hash. Make the line with `htpasswd -nB`. |
| A large image breaks off after a minute, each time | The layer takes longer than 60 seconds. Set `requestTimeout: "15m"`. The log of zot says `i/o timeout`. |
| After a login the web page shows only what is open, as before it | It was opened on plain HTTP, and the browser threw the cookie away. Open it with https. |
| `webPage` is `true`, and the address shows no page | `image` names a minimal build. |
| Publishing stops with an error of the server | Look whether the volume is full. |

## Change a password, or add a user

Change the Secret. zot reads the file again by itself, within about two minutes: that is how long Kubernetes takes
to bring it into the pod. A user that is taken out can no longer publish after that. Delete the pod to have it at once.

⚠ **With `webPage: true`, always delete the pod when you take a user out or replace a password that somebody else may know.** A browser that
was logged in on the page keeps its rights for up to two hours after the login, and can publish with them. A new pod forgets all logins
of the page.

With `publishers` set, a new user can only fetch. To let them publish, add the name there too, and apply.

## Let only some users publish, in a registry that runs

Add `publishers` with the names of those who publish, and apply. The pod is replaced, and the registry is away for some
seconds. From then on every other user of the Secret can only fetch. Look first who publishes today: a name that is missing
in the list, or spelled in another way, is refused with 403.

## Switch the web page on or off

Set `webPage` and apply. The pod is replaced by one with the other build of zot, on the same volume: every image stays, both
ways. With the page zot adds a file `meta.db` and a folder `_sessions` to the volume. They hold what the search needs and who
is logged in on the page, and the minimal build leaves them alone.

With an `image` of your own, name a full build. The minimal one starts with `webPage: true` too, and shows no page.

## Grow the volume

The storage class has to allow it. Kubernetes refuses a changed claim template, so an apply with
another `storage.data.size` fails until the StatefulSet is made anew. The claim, its data and the running
pod stay.

1. `kubectl patch pvc data-images-zot-0 --namespace registry --patch '{"spec":{"resources":{"requests":{"storage":"50Gi"}}}}'`
2. Set `storage.data.size: "50Gi"` and apply. OPM refuses it and changes nothing.
3. `kubectl delete statefulset images-zot --namespace registry --cascade=orphan`
4. Apply once more. The controller does that by itself.

## Back up the volume, and bring it back

The images are plain files. Beside them zot keeps the database `cache.db`, and `meta.db` with `webPage: true`. ⚠ **A backup that was
made while zot ran can hold a torn copy of these two, and then zot does not start.** Without them it starts, and has every image that is
whole in the copy.

So for a volume that is backed up, set `freshDatabases: true`. A step before zot then takes both away at every start of the pod, and
nobody has to think of it after a restore. Without that setting, delete them in the volume before zot starts on it again.

- What was published while the backup ran can be missing. Publish it again.
- On the page the stars, the bookmarks and the counts of downloads begin anew at each such start, and it shows when an image was built in
  place of when it was published.
- A start takes some seconds longer, about 4 with 1500 images.
- With `webPage: true` the backup also holds the folder `_sessions` with the logins on the page. They last two hours, and a new pod takes none
  of them.

## Make room

With `allowDelete: true`, `oras manifest delete registry.example.com/tools/hello:1.0.0` takes a version away. zot frees
its room by itself some hours later, once nothing else uses the same layers.
