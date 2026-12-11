## Context

`metallb/module.cue`, `metallb/components.cue`, `metallb/README.md`,
`metallb/DEPLOYMENT_NOTES.md` and `DESIGN_PATTERNS.md`. The speaker mounts its memberlist key as
a Secret volume at `/etc/ml_secret_key` and reads the file `secretkey` there (upstream v0.16.1:
`filepath.Join(METALLB_ML_SECRET_KEY_PATH, k8s.MLSecretKeyName)`, `MLSecretKeyName = "secretkey"`).
Patterns in play: optional field guards (section 6), the sensitive-field rule and "Secrets by
reference" (section 1), which this change extends with an additive variant.

## Goals / Non-Goals

**Goals:**
- An instance can name an existing Secret and carry no key value.
- An instance that sets `memberlistKey` renders exactly what version 3.0.2 renders.
- The module path stays `metallb@v3`.

**Non-Goals:**
- Removing `memberlistKey`. That would be `feat!` and a new path major.
- Creating the Secret, or letting the controller create it (`--ml-secret-name`).
- Checking the Secret's content. CUE cannot read the cluster.

## Decisions

- `memberlistSecretRef?: {name!}` beside `memberlistKey`, not seafile's
  `secretNames?: {<slot>?}`. The module MUST NOT change what an existing instance renders, so the
  reference cannot default to a name derived from the instance: a default would make the
  reference the active source for every instance. A struct with a required `name` is off unless
  set and leaves room for a later optional field.
- No `key` field (Principle V). The Secret MUST hold the key under `secretkey`, as upstream's chart
  expects of its configured Secret. A later `key` field would be additive; removing one would
  not.
- `_speakerKeySource: matchN(1, [{memberlistKey!: _}, {memberlistSecretRef!: _}]) & speaker`, a
  hidden sibling in `#config`. An embedded `matchN` in `speaker` makes `speaker` and every struct
  in it accept unknown fields (CUE v0.17.1), so a typo such as `logLvel` would build; the sibling
  keeps `speaker` closed. `memberlistKey` changes from required to optional; the one-of keeps it
  required in effect unless the reference is set. Every instance that built before builds the
  same, and `speaker`'s closedness is unchanged.
- The volume projects `items: [{key: "secretkey", path: "secretkey"}]`, so only that key is
  mounted and a Secret without it fails at mount.
- Both sources are hoisted guards at component level, as the module already does for
  `resources`, to stay clear of the CUE v0.17 closedness regression on closed blueprint specs.
- `controller-role`'s scoped `list` rule names `_memberlistSecretName`: the rendered name by
  default, the referenced name with the reference. This mirrors upstream's chart, which names its
  configured Secret there. It changes nothing the controller can do: `resourceNames` grants
  nothing on `list`, and the controller already has unscoped Secret verbs in its namespace.

## Research & Decisions

### Rendered comparison with version 3.0.2
**Context**: the change must not alter any object for an instance that sets `memberlistKey`.
**Explored**: `opm module build` of `origin/main` and this tree, instance `metallb`, namespace
`metallb-system`, with debugValues and with a values file that sets only `memberlistKey`. Also
renders with the reference and with invalid values (both, neither, bad name, missing name, an
unknown field under `speaker` or the reference), compared object by object after a YAML parse.
**Decision**: both default-path renders are byte-identical to version 3.0.2 (same sha256). The
reference removes the memberlist Secret and changes only the speaker volume's source and the
controller Role's `resourceNames`. Every invalid case fails at build. Neither set fails with
`cannot reference optional field: memberlistKey` rather than the one-of message; both set names
`_speakerKeySource`.
**Rationale**: no running instance changes on upgrade unless it opts in.

### Key the speaker reads
**Context**: a Secret created by another tool may use another data key.
**Explored**: upstream v0.16.1 `speaker/main.go` and `internal/k8s/k8s.go`.
**Decision**: require the data key `secretkey` and mount only it, at the path `secretkey`.
**Rationale**: the speaker reads only that file name; the env var names the directory. The
consumer that needs the reference creates its Secret itself and can use that key.

## Risks / Trade-offs

- A missing Secret or key stops the speaker pod at start -> README and `DEPLOYMENT_NOTES.md`
  say the Secret must exist before the apply.
- Moving an applied instance to the reference prunes `{instance}-speaker-memberlist`; a new
  Secret with that name would be pruned with it -> `DEPLOYMENT_NOTES.md` says to use another
  name and the same key value. Not tested on a cluster.
- A new key value splits the memberlist during the rolling update -> the notes say to keep the
  key value when moving and to rotate afterwards with a restart.

## Durable decisions

- The additive variant of "Secrets by reference" (optional value field, `<name>SecretRef`,
  the `matchN` one-of on a hidden sibling, the `items` projection, the move) lands in `DESIGN_PATTERNS.md` (done in section 1).
- The two key sources, the projection and the move from the value to the reference land in
  `metallb/DEPLOYMENT_NOTES.md` (done in section 1).
