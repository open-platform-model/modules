## Why

The metallb module takes the speaker's memberlist gossip key as the plain string
`speaker.memberlistKey` and renders the Secret `{instance}-speaker-memberlist` from it. An
operator who applies an instance with a tool that stores the instance values in a cluster object
stores the key in that object too. An operator who creates secrets outside OPM (SOPS, a secret
operator) cannot use the module without copying the key into the values. The speaker only needs a
Secret volume, so the module can mount a Secret that already exists and take its name instead.

## What Changes

**`metallb/` (release class `feat:`):**

- Add `speaker.memberlistSecretRef?: {name!}`. `name` names an existing Secret in the speaker's
  namespace that holds the key under the data key `secretkey`, the key upstream MetalLB uses.
- `speaker.memberlistKey` becomes optional. `#config` requires exactly one of the two with
  `matchN(1, ...)` on a hidden sibling, so setting both or neither fails at build and `speaker`
  stays closed.
- With the reference, the module renders no memberlist Secret. The speaker's `memberlist` volume
  mounts the named Secret by exact name with only the key `secretkey`, the file the speaker
  reads. `controller-role`'s `resourceNames` entry for the memberlist Secret follows the
  referenced name.
- With `memberlistKey`, every rendered object is byte-identical to version 3.0.2.
- README and `DEPLOYMENT_NOTES.md` document both sources, an example and the move from the value
  to the reference. `DESIGN_PATTERNS.md` gains the additive variant of "Secrets by reference".

**Path major does not move.** The change removes no field, renames no field, changes no default
and changes no rendered object for an instance that builds today. It stays
`opmodel.dev/modules/metallb@v3`.

## Before / After

**Before**

```cue
// metallb/module.cue
speaker: {
	logLevel:   "debug" | *"info" | "warn" | "error"
	resources?: res.#ResourceRequirementsSchema
	memberlistKey: string
}

// metallb/components.cue (speaker)
spec: secrets: memberlist: data: secretkey: #config.speaker.memberlistKey
spec: volumes: memberlist: secret: {from: spec.secrets.memberlist, defaultMode: 420}

// controller-role
{resources: ["secrets"], verbs: ["list"], resourceNames: ["metallb-speaker-memberlist"]}
```

**After**

```cue
// metallb/module.cue
speaker: {
	logLevel:   "debug" | *"info" | "warn" | "error"
	resources?: res.#ResourceRequirementsSchema
	memberlistKey?: string
	memberlistSecretRef?: {
		name!: string & strings.MaxRunes(253) & =~"^[a-z0-9]([-a-z0-9.]*[a-z0-9])?$"
	}
}
_speakerKeySource: matchN(1, [{memberlistKey!: _}, {memberlistSecretRef!: _}]) & speaker

// metallb/components.cue (speaker, component level)
if #config.speaker.memberlistSecretRef == _|_ {
	spec: secrets: memberlist: data: secretkey: #config.speaker.memberlistKey
	spec: volumes: memberlist: secret: {from: spec.secrets.memberlist, defaultMode: 420}
}
if #config.speaker.memberlistSecretRef != _|_ {
	spec: volumes: memberlist: secretRef: {
		name: #config.speaker.memberlistSecretRef.name
		items: [{key: "secretkey", path: "secretkey"}]
		defaultMode: 420
	}
}

// controller-role
{resources: ["secrets"], verbs: ["list"], resourceNames: [_memberlistSecretName]}
```

Rendered with `memberlistSecretRef: name: "metallb-memberlist"`: the Secret
`metallb-speaker-memberlist` is gone; the speaker DaemonSet's `memberlist` volume becomes
`secret: {secretName: metallb-memberlist, items: [{key: secretkey, path: secretkey}], defaultMode: 420}`;
the Role `metallb-controller` names `metallb-memberlist`. Nothing else changes.

## Catalog contract

Requires `opmodel.dev/core@v2` v2.0.0-beta.4 and `opmodel.dev/catalogs/opm@v4` v4.6.0, the pins
the module already carries. No `task deps:update` is needed. The change uses the existing
`secretRef:` volume source of `#VolumeSchema` (resources v1beta1); no new catalog member.

## Impact

- `metallb/`: `feat:`, a minor bump on the v3 path. No path major moves.
- An operator who sets `memberlistKey` does nothing. An operator who wants the reference creates
  the Secret first and follows the move in `DEPLOYMENT_NOTES.md`.
- Principle V: `memberlistSecretRef` is needed by an operator who must keep secret values out of
  the instance values; without it that operator cannot use the module. It has no `key` field:
  every tool that creates the Secret can name the key `secretkey`, upstream's chart has no such
  knob either, and adding one later is a `feat` while removing it would be a `feat!`.

## Enhancement

None.
