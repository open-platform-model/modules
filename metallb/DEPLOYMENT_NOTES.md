# metallb — Deployment Notes

## Memberlist key: a rendered Secret or a referenced one

The speaker reads its gossip key from the file `secretkey` in the directory
`METALLB_ML_SECRET_KEY_PATH` names (`/etc/ml_secret_key`), mounted from a Secret volume. It reads
the file once, at start. `#config.speaker` takes the key from exactly one of two sources;
`#config` enforces the choice with `matchN`, so both or neither fails at build.

| Source | Secret | Rendered by OPM | Volume source |
|---|---|---|---|
| `memberlistKey` | `{instance}-speaker-memberlist`, data key `secretkey` | yes | `secret:` from the speaker's `secrets:` entry |
| `memberlistSecretRef` | `name`, data key `secretkey` | no | `secretRef:` by exact name, `items` limited to `secretkey` |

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

`speaker.memberlistSecretRef.name` names a Secret that the operator creates before the apply, in
the speaker's namespace, with a tool of their choice. This is the additive variant of "Secrets by
reference" in `DESIGN_PATTERNS.md`: the reference sits beside the value field, so the module path
stays at its major.

- OPM renders no memberlist Secret and holds no key. The instance values carry the Secret's name
  only.
- The Secret must hold the gossip key under the data key `secretkey`. The volume mounts the Secret
  by its exact name with `items: [{key: secretkey, path: secretkey}]`, so only that key is
  mounted.
- The speaker pod does not start while the Secret or the key is missing (the volume is not
  `optional`).
- `controller-role`'s scoped `list` rule names the referenced Secret, as upstream's chart names its
  configured Secret. The rule grants nothing the controller's unscoped Secret rule does not.
- The controller does not create the Secret: the module sets neither `--ml-secret-name` nor
  `METALLB_ML_SECRET_NAME`.

### Moving an applied instance from `memberlistKey` to `memberlistSecretRef`

Not tested on a cluster. The order matters for two reasons. The apply that drops the rendered
Secret prunes `{instance}-speaker-memberlist`. And speaker pods only gossip with pods that use
the same key, so a rolling update to a new key splits the memberlist until every pod has rolled.

1. Create the new Secret under a **different** name than `{instance}-speaker-memberlist`, for
   example `metallb-memberlist`, with the **same** key value the instance uses today. A Secret
   that reuses the rendered name is pruned by the same apply that rolls the DaemonSet, so the
   first new speaker pod cannot mount it and the rollout stalls on that node, which stops
   announcing.
2. Replace `memberlistKey` with `memberlistSecretRef: name: "metallb-memberlist"` in the instance
   values and apply. The DaemonSet rolls to the new volume source and OPM prunes the old Secret.
3. Rotate the key afterwards. The old value was stored in the instance values, and possibly in
   their history, so treat it as exposed. Change the value in the new Secret, then restart the
   speaker DaemonSet: the speaker reads the key only at start, and a Secret change does not roll
   the pods. The memberlist is split until every pod has restarted.
