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
volume is a link to it. So neither the volume nor a copy of it holds a key.

A volume with a real file there comes from another installation. The pod stops and says so, because
that file may hold the only copy of its keys. Put its `SECRET_KEY`, `INTERNAL_TOKEN`, `JWT_SECRET` and
`LFS_JWT_SECRET` into the Secret, move the file away, and delete the pod.
