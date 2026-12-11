# metallb — Deployment Notes

## Memberlist key: a rendered Secret or a referenced one

The speaker reads its gossip key from the file `secretkey` in the directory
`METALLB_ML_SECRET_KEY_PATH` names (`/etc/ml_secret_key`), mounted from a Secret volume.
`#config.speaker` takes the key from exactly one of two sources; `#config` enforces the choice
with `matchN`, so both or neither fails at build.

| Source | Secret | Rendered by OPM | Volume source |
|---|---|---|---|
| `memberlistKey` | `{instance}-speaker-memberlist`, data key `secretkey` | yes | `secret:` from the speaker's `secrets:` entry |
| `memberlistSecretRef` | `name`, data key `key` (default `secretkey`) | no | `secretRef:` by exact name, `key` projected to the file `secretkey` |

### From a value (`memberlistKey`)

`speaker.memberlistKey` is a plain string. OPM creates and manages the Secret from it via the
speaker component's hand-authored `secrets:` entry (`components.cue`), which the volume mount
references — not the `// 0013:` interim sensitive-field pattern the other modules in this fleet
use, and not the removed legacy `res.#Secret` mechanism. The key is stored in the instance values
and in the rendered Secret.

The rendered Secret name is `{instance}-speaker-memberlist`. RBAC `resourceNames` scoping in
`controller-role` and the volume ref in the speaker's DaemonSet both depend on this exact rendered
name, which in turn depends on the ModuleInstance being named `metallb` (see the instance-naming
warning in `module.cue` and `README.md`).

### From an existing Secret (`memberlistSecretRef`)

`speaker.memberlistSecretRef: {name, key}` names a Secret that the operator creates before the
apply, in the speaker's namespace, with a tool of their choice. This is the "Secrets by
reference" pattern of `DESIGN_PATTERNS.md`, added beside the value field rather than in its
place, so the module path stays at its major.

- OPM renders no memberlist Secret and holds no key. The instance values carry the Secret's name
  only.
- The volume mounts the Secret by its exact name with `items: [{key: <key>, path: "secretkey"}]`,
  so only that key is mounted and it always lands under the file name the speaker reads.
- The speaker pod does not start while the Secret or the key is missing (the volume is not
  `optional`).
- `controller-role`'s `resourceNames` entry for the memberlist Secret follows `name`.
- The controller does not create the Secret: the module does not pass `--ml-secret-name`.

### Moving an applied instance from `memberlistKey` to `memberlistSecretRef`

Not tested on a cluster. The order matters for two reasons. The apply that drops the rendered
Secret prunes `{instance}-speaker-memberlist`. And speaker pods only gossip with pods that use
the same key, so a rolling update to a new key splits the memberlist until every pod has rolled.

1. Create the new Secret under a **different** name than `{instance}-speaker-memberlist`, for
   example `metallb-memberlist`, with the **same** key value the instance uses today. A Secret
   that reuses the rendered name is pruned by the next apply, and the speaker then fails to start
   on its next restart.
2. Replace `memberlistKey` with `memberlistSecretRef: name: "metallb-memberlist"` in the instance
   values and apply. The DaemonSet rolls to the new volume source and OPM prunes the old Secret.
3. Rotate the key later, if wanted, by changing the value in the new Secret and restarting the
   speaker DaemonSet: a Secret change does not roll the pods by itself.
