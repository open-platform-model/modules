# authelia deployment notes

## Names that never change

They are fixed by the first version. A later one that changes them cuts an instance off from its second factors.

| What | Name |
| --- | --- |
| Claim | `data-<instance>-authelia-0` (volume `data`, component `authelia`) |
| Service | `<instance>-authelia`, port 80 |
| Database in the pod | `/data/db.sqlite3` |

## The order of the pod

1. `before-start`: the script in `beforeStart`, when it is set.
2. `setup`: checks the Secret, copies each key to memory, and lets Authelia check the whole configuration.
3. `authelia`: changes the database to its version, asks the LDAP server, and starts.

Authelia itself runs with an empty `SESSION_SECRET`, `OIDC_HMAC_SECRET` or `SMTP_PASSWORD` and says nothing. With an empty
`OIDC_HMAC_SECRET` its tokens can be forged. So `setup` checks each key, and Authelia reads only the copies that it checked.

The configuration lies in three files, and Authelia puts them together, the later one wins: `settings.json` (your `settings`),
`module.json` (what the module sets), and `oidc-key.yml`, which `setup` writes in memory. Authelia's template filter is off, so
`{{` in a setting is only text.

## When the pod does not start

| What you see | Why, and what to do |
| --- | --- |
| An event `secret "..." not found` or `references non-existent secret key` | Make the Secret, or add the key. The pod goes on by itself. |
| `setup` stops and names a key of the Secret | Correct the Secret. The pod goes on by itself. |
| `setup` stops with `Authelia does not take this configuration` | The lines above it say what, such as a name in `settings` that Authelia does not know. Correct it, apply, and **delete the pod**. |
| `Error occurred running a startup check` with `provider=user` | The LDAP server does not answer, or refuses `ldap.user`. Authelia tries again by itself. |
| `the configured encryption key does not appear to be valid for this database` | `STORAGE_ENCRYPTION_KEY` is another one than before. Put the old one back. |
| `before-start` fails | Correct `beforeStart.script`, apply, and **delete the pod**. |

Kubernetes does not replace a pod of a StatefulSet that never became ready. So after a corrected value, delete the pod
by hand. A corrected Secret needs no such step.

The steps below are for an instance `login` in the namespace `login`, with the claim `data-login-authelia-0`.

## Save the data

Save two things, and keep them apart:

- **The Secret.** With another `STORAGE_ENCRYPTION_KEY`, Authelia does not start with the old database.
- **The database**, as a copy made by SQLite. A plain copy of `db.sqlite3`, taken while Authelia writes, can be broken. It holds
  second factors and who signed in when. Without it everybody has to add their second factor again. Accounts and passwords are in
  the LDAP server.

The image of Authelia has no `sqlite3`. Run one beside it that writes `.backup /data/export.db`, as user and group 1000,
and on the same node, because the volume is `ReadWriteOnce`. Then copy `export.db`.

## Put a backup back

1. Where the controller runs, set `spec.suspend: true` in the `ModuleInstance`. Then stop Authelia:
   `kubectl scale statefulset login-authelia --namespace login --replicas 0`
2. Put the saved copy onto the volume as `restore.db`, owned by user and group 1000, and the Secret into the namespace.
3. Set this script, take `suspend` away, and apply:

   ```cue
   beforeStart: script: """
   	if [ -e restore.db ]; then
   	  rm -f db.sqlite3-wal db.sqlite3-shm
   	  mv restore.db db.sqlite3
   	fi
   	"""
   ```

The script can stay in the values: it acts only while there is a `restore.db`. **Never let it look for `export.db`.** An export
that lies there since the last backup would replace the database at the next start.

## Make the volume larger

The storage class has to allow it. Kubernetes refuses a changed claim template, so an apply with another
`storage.data.size` fails until the StatefulSet is made anew. The claim, its data and the running pod stay.

1. `kubectl patch pvc data-login-authelia-0 --namespace login --patch '{"spec":{"resources":{"requests":{"storage":"2Gi"}}}}'`
2. Set `storage.data.size: "2Gi"` and apply. OPM refuses it and changes nothing.
3. `kubectl delete statefulset login-authelia --namespace login --cascade=orphan`
4. Apply once more. The controller does that by itself.
