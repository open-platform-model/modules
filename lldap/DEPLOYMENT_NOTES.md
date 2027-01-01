# lldap deployment notes

## Names that never change

They are fixed by the first version. A later one that changes them cuts an instance off from its accounts.

| What | Name |
| --- | --- |
| Claim | `data-<instance>-lldap-0` (volume `data`, component `lldap`) |
| Service | `<instance>-lldap`, ports 80 and 3890 |
| Database in the pod | `/data/users.db` |

## The order of the pod

1. `before-start`: the script in `beforeStart`, when it is set.
2. `setup`: checks the Secret, changes the database to the version of this LLDAP, and makes groups and accounts for
   programs.
3. `lldap`: the server.

- `setup` copies each key that it has checked to memory, and LLDAP reads the copies. LLDAP itself runs with an empty
  `JWT_SECRET` and says nothing, and then anybody can sign a login for `admin`.
- `setup` runs an LLDAP that listens inside the pod only. So nobody reaches it before the groups are there, and no
  probe stops a change of the database halfway.
- An account that `setup` made has the display name `Program <name>`. By that it knows its own accounts and leaves those of people
  alone. Do not change that display name.

## When the pod does not start

| What you see | Why, and what to do |
| --- | --- |
| An event `secret "..." not found` or `references non-existent secret key` | Make the Secret, or add the key. The pod goes on by itself. |
| `setup` stops and names a key of the Secret | Correct the Secret. The pod goes on by itself. |
| `setup` stops with `is there already and was not made for a program` | A person has that name. Take another one in `programs`, apply, and **delete the pod**. |
| `setup` stops after a line of LLDAP about the private key | `KEY_SEED` is another one than before. Put the old one back. |
| `before-start` fails | Correct `beforeStart.script`, apply, and **delete the pod**. |

Kubernetes does not replace a pod of a StatefulSet that never became ready. So after a corrected value, delete the pod
by hand. A corrected Secret needs no such step.

The steps below are for an instance `people` in the namespace `people`, with the claim `data-people-lldap-0`.

## Save the data

Save two things, and keep them apart:

- **The Secret.** With another `KEY_SEED`, LLDAP does not start with the old database.
- **The database**, as a copy made by SQLite. A plain copy of `users.db`, taken while LLDAP writes, can be broken. It
  holds the names and mail addresses of all people, so keep it as safe as the page.

The image of LLDAP has no `sqlite3`. Run one beside it that writes `.backup /data/export.db`, as user and group 1000,
and on the same node, because the volume is `ReadWriteOnce`. Then copy `export.db`.

## Put a backup back

1. Where the controller runs, set `spec.suspend: true` in the `ModuleInstance`. Then stop LLDAP:
   `kubectl scale statefulset people-lldap --namespace people --replicas 0`
2. Put the saved copy onto the volume as `restore.db`, owned by user and group 1000, and the Secret into the namespace.
3. Set this script, take `suspend` away, and apply:

   ```cue
   beforeStart: script: """
   	if [ -e restore.db ]; then
   	  rm -f users.db-wal users.db-shm
   	  mv restore.db users.db
   	fi
   	"""
   ```

The script can stay in the values: it acts only while there is a `restore.db`. **Never let it look for `export.db`.** An export
that lies there since the last backup would replace the database at the next start.

## Make the volume larger

The storage class has to allow it. Kubernetes refuses a changed claim template, so an apply with another
`storage.data.size` fails until the StatefulSet is made anew. The claim, its data and the running pod stay.

1. `kubectl patch pvc data-people-lldap-0 --namespace people --patch '{"spec":{"resources":{"requests":{"storage":"2Gi"}}}}'`
2. Set `storage.data.size: "2Gi"` and apply. OPM refuses it and changes nothing.
3. `kubectl delete statefulset people-lldap --namespace people --cascade=orphan`
4. Apply once more. The controller does that by itself.
