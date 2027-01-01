# forgejo deployment notes

## Names that never change

They are fixed by the first version. A later one that changes them cuts an instance off from its data.

| What | Name |
| --- | --- |
| Claim | `data-<instance>-forgejo-0` (volume `data`, component `forgejo`) |
| Path of the config file in the pod | `/var/lib/gitea/custom/conf/app.ini` |
| Path of the volume in the pod | `/var/lib/gitea`, with the database in `data/gitea.db` |

- Kubernetes never changes a claim template. A renamed instance, component or volume gets a new,
  empty claim.
- Forgejo writes the path of its config file into the hooks of every repository. With another path,
  every push to an old repository fails.

## The order of the pod

1. `before-start`: the script in `beforeStart`, when it is set.
2. `setup`: the link to the config file, the change of the database (`forgejo migrate`), and the
   first account, when `admin` is set and the database holds no account.
3. `forgejo`: the server.

The database is changed before the server starts, so no probe stops it halfway. A script that puts
a database in place has to run before that, so the order of the first two is fixed too.

## The config file is in memory

`/etc/forgejo/app.ini` is written anew at each start, from the values and the Secret. The file on the
volume is a link to it. So neither the volume nor a copy of it holds a key of the Secret.

Forgejo's own way is to write three more private keys to the volume. The module prevents that: OAuth2
signs with `JWT_SECRET` (`JWT_SIGNING_ALGORITHM: "HS256"`), the key for the identity of Actions jobs lies in
memory, new at each start of the pod, and the SSH key of the server comes from the Secret. Three settings bring
such keys back to the volume: [the README](README.md#settings-by-forgejos-own-names) names them.

Only `setup` reads the Secret. It checks each key and copies it to memory, and Forgejo reads the copies. Without
the check, Forgejo runs with an empty `SECRET_KEY`, and in place of another key that it cannot use it makes one of
its own at each start. It reports neither.

A volume with a real file there comes from another installation. The pod stops and says so, because
that file may hold the only copy of its keys. Put its `SECRET_KEY`, `INTERNAL_TOKEN`, `JWT_SECRET` and
`LFS_JWT_SECRET` into the Secret, move the file away, and delete the pod. No shell reaches the volume while
the pod stops, so let the script do it once:

```cue
beforeStart: script: "[ -L custom/conf/app.ini ] || mv custom/conf/app.ini old-app.ini"
```

With `ssh`, the other installation has its SSH key in `ssh/gitea.rsa` on the volume. Put that one into the
Secret as `SSH_HOST_KEY`, and every computer goes on recognizing the forge.

The old files still hold their keys. When the forge runs, delete `old-app.ini` and the folders `ssh`, `jwt` and
`actions_id_token`.

When the old `SECRET_KEY` is empty, make a new one. Accounts and repositories stay, but every second factor has
to be set up again: `forgejo admin user reset-mfa --username <name>` in the pod takes the old one away.

## When the pod does not start

| What you see | Why, and what to do |
| --- | --- |
| `Init:0/1` or `Init:0/2`, and an event `secret "..." not found` | There is no Secret of that name in the namespace. Make it, and the pod goes on by itself. |
| The same, and an event `references non-existent secret key` | The Secret lacks the key in the event. Add it, and the pod goes on by itself. |
| `setup` stops and names a key of the Secret | Correct the Secret. The pod goes on by itself. |
| `setup` stops with `... is a real file from another installation` | See the section above. |
| `setup` stops with `name is reserved` | Forgejo keeps that name for itself, such as `admin`. Take another `admin.username`, apply, and **delete the pod**. |
| `setup` fails again and again with `no such column` | A change of the database was cut off. Put the backup back. |
| `before-start` fails | Correct `beforeStart.script`, apply, and **delete the pod**. |

**Leave the pod alone while `setup` changes the database.** A change that is cut off can leave a database that
no Forgejo reads. The log of `setup` says `the database is ready` when it is over. A deleted pod has 75 seconds to
end, so a short change survives it. These cut it off at once: `--force`, a limit of memory in `resources` that is too
small, and a node that goes down.

Kubernetes does not replace a pod of a StatefulSet that never became ready. So after each corrected value,
delete the pod by hand. A corrected Secret needs no such step.

The steps below are for an instance `forge` in the namespace `git`, with the claim
`data-forge-forgejo-0`.

## Save the data

Save two things, and keep them apart:

- **The Secret.** Without the same `SECRET_KEY`, second factors and other values that Forgejo stores
  encrypted cannot be read any more. With another `SSH_HOST_KEY`, every computer warns of a wrong forge.
- **The volume**, with a copy of the database made by SQLite. A plain copy of `data/gitea.db`, taken
  while Forgejo writes, can be broken. The volume holds private repositories and hashes of passwords, so
  keep a copy as safe as the forge. No password and no key of the Secret is on it.

This pod writes the copy to `export.db` on the volume, while Forgejo runs. It uses the image of Forgejo
**with** root rights, because only that one brings `sqlite3`. A `ReadWriteOnce` volume lets two pods in
only on one node, and `podAffinity` puts them there.

```yaml
apiVersion: v1
kind: Pod
metadata: {name: forge-export, namespace: git}
spec:
  restartPolicy: Never
  automountServiceAccountToken: false
  securityContext:
    runAsNonRoot: true
    runAsUser: 1000
    runAsGroup: 1000
    seccompProfile: {type: RuntimeDefault}
  affinity:
    podAffinity:
      requiredDuringSchedulingIgnoredDuringExecution:
        - topologyKey: kubernetes.io/hostname
          labelSelector:
            matchLabels:
              app.kubernetes.io/name: forgejo
              module-instance.opmodel.dev/name: forge
  containers:
    - name: export
      image: codeberg.org/forgejo/forgejo:15.0.15
      command: [sqlite3, /data/data/gitea.db, ".backup /data/export.db"]
      securityContext:
        allowPrivilegeEscalation: false
        capabilities: {drop: [ALL]}
      volumeMounts: [{name: data, mountPath: /data}]
  volumes:
    - name: data
      persistentVolumeClaim: {claimName: data-forge-forgejo-0}
```

The pod runs once. **Before the next save, delete it:** `kubectl delete pod forge-export --namespace git`. Else
nothing runs, and `export.db` stays the old one.

Afterwards copy the volume with the tool of your choice.

## Put a backup back

1. Where the controller runs, set `spec.suspend: true` in the `ModuleInstance`, so that it does not start
   the pod again. Then stop Forgejo:
   `kubectl scale statefulset forge-forgejo --namespace git --replicas 0`
2. Put the saved files back onto the volume, owned by user and group 1000, and the Secret into the
   namespace.
3. Rename `export.db` at the top of the volume to `restore.db`.
4. Set this script, take `suspend` away, and apply:

   ```cue
   beforeStart: script: """
   	if [ -e restore.db ]; then
   	  rm -f data/gitea.db-wal data/gitea.db-shm
   	  mv restore.db data/gitea.db
   	fi
   	"""
   ```

The script can stay in the values: it acts only while there is a `restore.db`, and can be cut off at any point.
**Never let it look for `export.db`.** An export that lies there since the last backup would replace the database at
the next start. **And never delete `data/gitea.db-wal` without a database to put in place.** It holds what was
written last.

Repositories and database are not saved at the same moment. A push from that time can be in one and
not in the other.

## Update Forgejo

A new version of the module can bring a newer Forgejo. `setup` changes the database before the server
starts, and `kubectl logs --namespace git forge-forgejo-0 -c setup` shows each step. An older Forgejo cannot read the
database afterwards, so save the data first. The way back is that backup, with the older version of the
module.

## Make the volume larger

The storage class has to allow it. Kubernetes refuses a changed claim template, so an apply with
another `storage.data.size` fails until the StatefulSet is made anew. The claim, its data and the running
pod stay.

1. `kubectl patch pvc data-forge-forgejo-0 --namespace git --patch '{"spec":{"resources":{"requests":{"storage":"20Gi"}}}}'`
2. Set `storage.data.size: "20Gi"` and apply. OPM refuses it and changes nothing. The opm CLI also warns not to
   delete the StatefulSet yet, because an application can start on a new, empty disk. Here it cannot: the claim
   keeps its name.
3. `kubectl delete statefulset forge-forgejo --namespace git --cascade=orphan`
4. Apply once more. The controller does that by itself.
