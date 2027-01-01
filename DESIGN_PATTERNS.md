# OPM Module Design Patterns

This document collects reusable CUE patterns found across the modules in this directory. Read it before writing a new module — most of what you need is already solved here.

Patterns are extracted from `modules/jellyfin/` and `modules/wolf/`. Every code example is taken from those sources verbatim. Neither module is on `main` any more (jellyfin moved to `github.com/emil-jacero/opm-modules` in 2026-09, wolf stayed on the v0 line); the examples stand because the patterns do.

---

## Table of Contents

1. [Catalog Schema Helpers](#1-catalog-schema-helpers)
2. [Local #storageVolume Definition](#2-local-storagevolume-definition)
3. [Volume Flattening with _allVolumes](#3-volume-flattening-with-_allvolumes)
4. [Volume Type-Switch Rendering](#4-volume-type-switch-rendering)
5. [ConfigMap Rendering](#5-configmap-rendering)
6. [Optional Field Guards with != _|_](#6-optional-field-guards-with--_)
7. [Private Schema Helpers (_#name)](#7-private-schema-helpers-_name)
8. [LinuxServer.io Environment Convention](#8-linuxserverio-environment-convention)
9. [Init Container Config-Seeding Pattern](#9-init-container-config-seeding-pattern)
10. [Sidecar Container Pattern](#10-sidecar-container-pattern)
11. [debugValues Block](#11-debugvalues-block)
12. [Component Trait Composition](#12-component-trait-composition)
13. [Module Identity](#13-module-identity)
14. [Objects Rendered as Written](#14-objects-rendered-as-written)
15. [Vendored CRDs](#15-vendored-crds)

---

## 1. Catalog Schema Helpers

Import `opmodel.dev/opm/v1alpha1/schemas@v1` and use its definitions instead of writing raw field constraints by hand. Three helpers cover almost all common needs.

### schemas.#Image

Represents a container image reference. Always embed and narrow the defaults for the module's primary image.

```cue
import schemas "opmodel.dev/opm/v1alpha1/schemas@v1"

image: schemas.#Image & {
    repository: string | *"linuxserver/jellyfin"
    tag:        string | *"latest"
    digest:     string | *""
}
```

`digest` defaults to `""` (resolved at deploy time). When a module uses multiple images — for example, a main container plus an init container and a sidecar — each gets its own `schemas.#Image` field:

```cue
// wolf/module.cue
image:     schemas.#Image & { repository: string | *"ghcr.io/games-on-whales/wolf", tag: string | *"stable", digest: string | *"" }
initImage: schemas.#Image & { repository: string | *"ttl.sh/wolf-init", tag: string | *"latest", digest: string | *"" }

dind: {
    image: schemas.#Image & { repository: string | *"docker", tag: string | *"dind", digest: string | *"" }
}
```

### schemas.#ResourceRequirementsSchema

Represents CPU/memory resource requests and limits. Mark the entire field optional with `?` — when absent, no resource constraints are applied to the container.

```cue
// jellyfin/module.cue
resources?: schemas.#ResourceRequirementsSchema & {
    requests?: {
        cpu?:    *"500m" | _
        memory?: *"1Gi" | _
    }
    limits?: {
        cpu?:    *"4000m" | _
        memory?: *"4Gi" | _
    }
}
```

In `components.cue`, propagate it conditionally:

```cue
if #config.resources != _|_ {
    resources: #config.resources
}
```

For modules with sidecars, each container that can have independent resource limits takes its own optional `resources?` field (see wolf's `dind.resources` and `manager.resources`).

### Sensitive fields (interim rule, pending enhancement 0013)

Until `core` publishes 0013's `#Secret`, a sensitive `#config` field — API key, password,
JWT secret — is typed `string`, not wrapped in any catalog secret schema. No module names
a component `opm-secrets`. A module may instead reference a Secret that already exists and take
no value at all: see "Secrets by reference" below.

```cue
// module.cue
// 0013: becomes c.#Secret when core ships it; plain string until then.
jwtSecret: string
```

In `components.cue`, inject it via `value:` in the env entry, not `from:`:

```cue
JWT_SECRET: {
    name: "JWT_SECRET"
    // 0013: back to `from:` when the catalog regains an env secret path.
    value: #config.jwtSecret
}
```

The value lands in the rendered manifest in clear. Accepted until enhancement 0013
lands a published `#Secret`; each module's `README.md` states it. Every changed field
and env site carries the `// 0013:` marker so reintroduction of the real `#Secret` is a
grep.

### Secrets by reference

A module that takes no secret value references a Secret that exists before the apply. Use this
when the operator creates secrets outside OPM, because the instance values are stored in a
cluster object and a value there is stored with them. `seafile` is the first module on this
pattern.

- `#config` has no secret field. It has an optional `secretNames?: {<slot>?: string}`, one slot
  per Secret, with no default in `#config` and a DNS-1123 subdomain constraint on each name (the
  pattern and at most 253 characters, via `import "strings"`).
- The component computes the default name from the instance name and lets the slot override it.
  The conditional is hoisted, as in section 6.
- The container reads the Secret with `envFrom: [{secretRef: name: _envSecretName}]`. The module
  renders no `Secret` and does not use `res.#Secrets`.
- The README and `DEPLOYMENT_NOTES.md` list each Secret: slot, default name, keys, and the
  container that reads it. A missing Secret stops the pod; a missing key does not, because
  `envFrom` takes the keys that exist.
- `debugValues` holds Secret names only.

```cue
// module.cue
secretNames?: {
    seafileEnv?: string & strings.MaxRunes(253) & =~"^[a-z0-9]([-a-z0-9.]*[a-z0-9])?$"
}

// components.cue
_envSecretName: string | *"\(#ctx.instance.name)-seafile-env"
if #config.secretNames != _|_ if #config.secretNames.seafileEnv != _|_ {
    _envSecretName: #config.secretNames.seafileEnv
}
```

Removing a secret field and the Secret it fed is a breaking change (`feat!`).

**When the app reads its secrets from files, mount them** with a `secretRef:` volume and one entry in `items` per key.
A missing key then stops the pod, and the event names it. An empty or unusable one does not. Where that is dangerous,
check it in an init container, and let the app read a checked copy in memory: the Secret can change while the pod runs,
and init containers do not run again when only the app restarts. `forgejo` is the first module on this pattern.

**Additive variant: a reference beside the value field.** A module that already takes a secret
value can add the reference without removing the value, so the change is a `feat` and the path
major stays. `metallb` (`speaker.memberlistKey` / `speaker.memberlistSecretRef`) is the first
module on this variant.

- The value field becomes optional and gains an optional `<name>SecretRef?: {name!}` sibling.
  `#config` requires exactly one of the two with `matchN(1, [...])` on a hidden sibling field,
  `_<name>Source: matchN(...) & <parent>`. Never embed `matchN` in the struct that holds the
  fields: an embedded `matchN` makes that struct, and every struct in it, accept unknown fields,
  so a typo builds. Relaxing the value field from required to optional breaks no instance: every
  instance that built before still sets it.
- `name` carries the DNS-1123 subdomain constraint above. The Secret holds the value under the
  data key the module rendered before. Add a `key` field only when a consumer needs another key:
  adding it later is a `feat`, removing it is a `feat!`.
- The rendered Secret and the reference are two hoisted guards (section 6), one per source. With
  the value, the module renders the Secret exactly as before, so an instance that sets the value
  renders byte-identical objects; prove it by rendering both trees with the same values.
- A volume reads the reference with the catalog's `secretRef:` source and
  `items: [{key: <key>, path: <file the app reads>}]`, so only that key is mounted and a Secret
  without it fails at mount. An env consumer reads it with `envFrom`, as above: the Secret's keys
  must be the env var names, because the catalog's env schema has no per-key Secret reference.
- Anything else that names the rendered Secret (RBAC `resourceNames`, an env value) follows the
  referenced name.
- The module's `DEPLOYMENT_NOTES.md` gives the move from the value to the reference: create the
  Secret under a name other than the rendered one, because the apply that drops the rendered
  Secret prunes that name.

```cue
// module.cue, inside #config
speaker: {
    memberlistKey?: string
    memberlistSecretRef?: {
        name!: string & strings.MaxRunes(253) & =~"^[a-z0-9]([-a-z0-9.]*[a-z0-9])?$"
    }
}
_speakerKeySource: matchN(1, [{memberlistKey!: _}, {memberlistSecretRef!: _}]) & speaker

// components.cue (component level, hoisted)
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
```

---

## 2. Local #storageVolume Definition

Define a `#storageVolume` struct in `module.cue` to give all volumes in a module a uniform shape. This single definition drives both the user-facing schema and the rendering logic in `components.cue`.

```cue
// jellyfin/module.cue
#storageVolume: {
    mountPath:     string
    type:          "pvc" | "emptyDir" | "nfs"
    size?:         string // required when type == "pvc"
    storageClass?: string // optional, only used when type == "pvc"
    server?:       string // required when type == "nfs"
    path?:         string // required when type == "nfs"
}
```

Then use it in `#config.storage`, narrowing defaults per volume:

```cue
storage: {
    config: #storageVolume & {
        mountPath: *"/config" | string
        type:      *"pvc" | "emptyDir" | "nfs"
        size:      string | *"10Gi"
    }
    backup?: #storageVolume & {
        mountPath: *"/config/data/backups" | string
    }
    media?: [Name=string]: #storageVolume
}
```

The `type` discriminant drives the volume type-switch in `components.cue` (see pattern 4). The optional fields (`size?`, `storageClass?`, `server?`, `path?`) are only required when the matching `type` is selected — document this in inline comments.

For modules with more storage types, add `hostPath` alongside `pvc`, `emptyDir`, and `nfs`:

```cue
// wolf/module.cue — storage config with hostPath support
storage: {
    config: {
        type:          *"pvc" | "hostPath" | "nfs"
        size:          string | *"20Gi"
        storageClass?: string
        path?:         string
        hostPathType?: *"Directory" | "DirectoryOrCreate"
        nfsServer?:    string
        nfsPath?:      string
    }
}
```

---

## 3. Volume Flattening with _allVolumes

When a module has a mix of required and optional volumes that all need to be rendered the same way, flatten them into a single hidden map first. This lets a single comprehension in `components.cue` handle the rendering loop.

```cue
// jellyfin/components.cue
_allVolumes: {
    config: #config.storage.config
    if #config.storage.backup != _|_ {
        backup: #config.storage.backup
    }
    if #config.storage.media != _|_ {
        for name, v in #config.storage.media {
            (name): v
        }
    }
}
```

The `_` prefix marks this as a hidden field — it is not part of the module's output, only an intermediate value. The `if != _|_` guards skip absent optional volumes. The `for ... in` loop spreads a named map (e.g., `media: { movies: ..., tvshows: ... }`) into top-level entries.

After flattening, a single comprehension renders all volumes and all volumeMounts uniformly:

```cue
volumeMounts: {
    for vName, v in _allVolumes {
        (vName): _volumes[vName] & {
            mountPath: v.mountPath
        }
    }
}
```

---

## 4. Volume Type-Switch Rendering

In `components.cue`, render each volume's backing storage by switching on the `type` field. CUE evaluates all `if` branches that are true — exactly one will be true for each volume entry.

```cue
// jellyfin/components.cue
volumes: {
    for name, v in _allVolumes {
        (name): {
            "name": name
            if v.type == "pvc" {
                persistentClaim: {
                    size: v.size
                    if v.storageClass != _|_ {
                        storageClass: v.storageClass
                    }
                }
            }
            if v.type == "emptyDir" {
                emptyDir: {}
            }
            if v.type == "nfs" {
                nfs: {
                    server: v.server
                    path:   v.path
                }
            }
        }
    }
}
```

For modules that also support `hostPath`, extend the switch:

```cue
// wolf/components.cue
if #config.storage.config.type == "hostPath" {
    hostPath: {
        path: #config.storage.config.path
        type: #config.storage.config.hostPathType
    }
}
```

The optional `storageClass` is itself guarded: `if v.storageClass != _|_`. This avoids emitting an empty field when the user has not provided a storage class.

---

## 5. ConfigMap Rendering

CUE can render structured config files directly into ConfigMap data values at build time. Use the encoding packages from the standard library.

### JSON — encoding/json

```cue
// jellyfin/components.cue
import "encoding/json"

configMaps: {
    "jellyfin-logging": {
        immutable: false
        data: {
            "logging.json": "\(json.Marshal({
                Serilog: {
                    MinimumLevel: {
                        Default: #config.logging.defaultLevel
                        if #config.logging.overrides != _|_ {
                            Override: #config.logging.overrides
                        }
                    }
                }
            }))"
        }
    }
}
```

### TOML — encoding/toml

```cue
// wolf/components.cue
import "encoding/toml"

data: {
    "config.toml": "\(toml.Marshal(#WolfTomlConfig & {
        config_version: #config.configVersion
        hostname:       #config.wolf.hostname
        uuid:           #config.uuid
        profiles:       #config.profiles
        if #config.gstreamer != _|_ {
            gstreamer: #config.gstreamer
        }
    }))"
}
```

### Template strings — XML, INI, and other formats

For formats without a CUE encoder (XML, INI), use CUE's multi-line string interpolation:

```cue
// sonarr/components.cue (planned)
_configXml: """
    <?xml version="1.0" encoding="utf-8"?>
    <Config>
      <BindAddress>*</BindAddress>
      <Port>\(#config.port)</Port>
      <AuthenticationMethod>\(_servarr.authMethod)</AuthenticationMethod>
      <Branch>\(_servarr.branch)</Branch>
      <LogLevel>\(_servarr.logLevel)</LogLevel>
      <UpdateMechanism>Docker</UpdateMechanism>
    </Config>
    """
```

Computed local values (like `_servarr` above) resolve optional config fields to their defaults before interpolation, keeping the template itself clean.

### Immutable vs mutable ConfigMaps

- Use `immutable: true` when a config change must trigger a pod restart (e.g., Wolf's `config.toml`). A content hash in the name forces rollout.
- Use `immutable: false` for seed configs that are only read by an init container. The pod can pick up changes on its next restart without the ConfigMap being recreated.

---

## 6. Optional Field Guards with != _|_

CUE represents an absent optional field as bottom (`_|_`). Use `!= _|_` to check whether an optional field has been set before referencing it.

**In module.cue (schema):** Mark optional fields with `?`.

```cue
publishedServerUrl?: string
logging?: { ... }
resources?: schemas.#ResourceRequirementsSchema
```

**In components.cue (rendering):** Guard every use of an optional field.

```cue
// Single guard
if #config.publishedServerUrl != _|_ {
    JELLYFIN_PublishedServerUrl: {
        name:  "JELLYFIN_PublishedServerUrl"
        value: #config.publishedServerUrl
    }
}

// Chained guards — both must be true
if #config.resources != _|_ if #config.resources.gpu != _|_ {
    securityContext: supplementalGroups: [44, 109]
}

// Guard on a nested optional struct
if #config.gpu.type == "nvidia" if #config.gpu.nvidia != _|_ {
    "nvidia-driver": volumes["nvidia-driver"] & {
        mountPath: "/usr/nvidia"
    }
}
```

Chain multiple `if` conditions without `&&` — CUE evaluates them in sequence. This is idiomatic for checking a value type discriminant and then an optional sub-field.

**Never let a default in `#config` depend on an optional field.** `if ssh != _|_ {SSH_PORT: int | *ssh.port}` passes
`cue vet`, but the field reaches the render without a value, and the error does not name it. Compute such a default in the
component. `_ownSettings` in `forgejo/components.cue` is an example.

---

## 7. Private Schema Helpers (_#name)

Use `_#name` (leading underscore + hash) to define a private schema that is only used internally within a module file. The underscore makes it a hidden field in CUE's output; the hash makes it a definition.

```cue
// wolf/module.cue
_#portSchema: uint & >0 & <=65535

#config: {
    networking: {
        httpsPort:   _#portSchema | *47984
        httpPort:    _#portSchema | *47989
        controlPort: _#portSchema | *47999
        rtspPort:    _#portSchema | *48010
        videoPort:   _#portSchema | *48100
        audioPort:   _#portSchema | *48200
    }
}
```

This keeps the constraint DRY when the same type is applied to many fields. Without `_#portSchema`, each port field would need to repeat `uint & >0 & <=65535` inline.

The same pattern applies to any repeated primitive constraint: log levels, storage class names, or enum sets used in more than two places.

---

## 8. LinuxServer.io Environment Convention

All LinuxServer.io images (Jellyfin, Sonarr, Radarr, SABnzbd, etc.) use the same four environment variables. Define them as required fields in `#config` with sensible defaults, then emit them uniformly in `components.cue`.

**In module.cue:**

```cue
puid:     int | *1000
pgid:     int | *1000
timezone: string | *"Europe/Stockholm"
umask?:   string  // optional; LinuxServer default is "022"
```

**In components.cue:**

```cue
env: {
    PUID: { name: "PUID", value: "\(#config.puid)" }
    PGID: { name: "PGID", value: "\(#config.pgid)" }
    TZ:   { name: "TZ",   value: #config.timezone }
    if #config.umask != _|_ {
        UMASK: { name: "UMASK", value: #config.umask }
    }
}
```

Note that `puid` and `pgid` are integers in CUE but must be emitted as strings in the env value — use string interpolation `"\(#config.puid)"`.

`UMASK` is optional. Only emit it when the user has explicitly set it; the LinuxServer.io default (`022`) is safe.

---

## 9. Init Container Config-Seeding Pattern

Applications that write runtime state into their config file (Sonarr, Radarr, Prowlarr, Bazarr) cannot have that file mounted directly from a ConfigMap — the mount would be read-only and break the application on startup.

The solution is a two-step init container seed:

1. CUE renders the desired config content into a ConfigMap at build time.
2. An init container (busybox) copies the seed file into the PVC only if it does not already exist.

**The init container command:**

```sh
[ -f /config/config.xml ] || cp /seed/config.xml /config/config.xml
```

This is idempotent: on first boot it seeds the config; on subsequent boots it does nothing, preserving all runtime modifications made by the application.

**In components.cue:**

```cue
// wolf/components.cue — init container accessing volumes by reference
initContainers: [{
    name:  "config-init"
    image: #config.initImage

    volumeMounts: {
        "wolf-config-toml": volumes["wolf-config-toml"] & {
            mountPath: "/etc/wolf-init/cfg"
            readOnly:  true
        }
        "wolf-config": volumes["wolf-config"] & {
            mountPath: "/etc/wolf"
        }
    }
}]
```

Key rules:

- The seed ConfigMap is mounted **read-only** in the init container. The main container does not mount the ConfigMap at all — it owns the PVC exclusively.
- Reference volumes as `volumes["name"] & { mountPath: "..." }` so the volume source type is included and passes the `matchN` constraint.
- The init container uses `traits_workload.#InitContainers` in the component's embedding list.

---

## 10. Sidecar Container Pattern

Optional sidecars (Exportarr, WolfManager, DinD) are built as CUE `let` bindings that produce a list, then concatenated into `sidecarContainers` with `list.Concat`.

```cue
// wolf/components.cue
import "list"

// Always-present sidecar — always a one-element list
let _dindSidecar = [{
    name:  "dind"
    image: #config.dind.image
    // ...
}]

// Conditional sidecar — zero or one element depending on config
let _managerSidecar = [if #config.manager != _|_ if #config.manager.enabled {
    {
        name:  "wolfmanager"
        image: #config.manager.image
        // ...
    }
}]

sidecarContainers: list.Concat([_dindSidecar, _managerSidecar])
```

This pattern keeps each sidecar's definition self-contained and makes the conditional logic explicit. `list.Concat` handles the case where a conditional sidecar produces an empty list — the result is simply the remaining sidecars.

For a simpler single optional sidecar (like Exportarr in the arr modules), the pattern is:

```cue
// Defined in #config as optional
exportarr?: #exportarrSidecar

// In components.cue — emit sidecar only when config is set
sidecarContainers: [
    if #config.exportarr != _|_ {
        {
            name:  "exportarr"
            image: #config.exportarr.image
            // ...
        }
    },
]
```

The component embedding must include `traits_workload.#SidecarContainers` to make the `sidecarContainers` field available.

---

## 11. debugValues Block

Every module must include a `debugValues` block in `module.cue` with concrete values for every field in `#config`. This allows `cue vet -c` to validate the full schema surface and catches constraint errors that only appear with concrete values.

```cue
// jellyfin/module.cue
debugValues: {
    image: {
        repository: "linuxserver/jellyfin"
        tag:        "latest"
        digest:     ""
    }
    port:        8096
    puid:        3005
    pgid:        3005
    timezone:    "Europe/Stockholm"
    serviceType: "ClusterIP"
    resources: {
        requests: { cpu: "500m", memory: "1Gi" }
        limits:   { cpu: "4000m", memory: "4Gi" }
        gpu: { resource: "gpu.intel.com/i915", count: 1 }
    }
    logging: {
        defaultLevel: "Information"
        overrides: { "Microsoft": "Warning", "System": "Warning" }
    }
    storage: {
        config: { mountPath: "/config", type: "pvc", size: "10Gi", storageClass: "local-path" }
        media: {
            movies:  { mountPath: "/media/movies", type: "pvc", size: "1Gi" }
            tvshows: { mountPath: "/media/tvshows", type: "pvc", size: "1Gi" }
            nas:     { mountPath: "/media/nas", type: "nfs", server: "192.168.1.1", path: "/mnt/data/media" }
        }
    }
}
```

Rules for `debugValues`:

- Every optional field (`?`) should be provided with a realistic value so `cue vet -c` exercises those branches.
- Every enum value should use the default to keep the example minimal.
- Use realistic but obviously-fake values for sensitive string fields (`"debug-secret-key-32chars"`).
- Use obviously-fake UUIDs for fields like `uuid` (`"00000000-0000-0000-0000-000000000001"`).

---

## 12. Component Trait Composition

Each component in `#components` is built by embedding catalog resource and trait definitions. Choose the set that matches the component's capabilities.

**Standard stateful single-container component:**

```cue
// jellyfin/components.cue
jellyfin: {
    resources_workload.#Container
    resources_storage.#Volumes
    resources_config.#ConfigMaps
    traits_workload.#Scaling
    traits_workload.#RestartPolicy
    traits_network.#Expose
    traits_security.#SecurityContext

    metadata: labels: "core.opmodel.dev/workload-type": "stateful"
}
```

**Complex component with init containers, sidecars, and host network:**

```cue
// wolf/components.cue
wolf: {
    resources_workload.#Container
    resources_storage.#Volumes
    resources_config.#ConfigMaps
    traits_workload.#InitContainers
    traits_workload.#SidecarContainers
    traits_workload.#Scaling
    traits_workload.#RestartPolicy
    traits_workload.#UpdateStrategy
    traits_workload.#GracefulShutdown
    traits_network.#HostNetwork
    traits_network.#Expose

    metadata: labels: "core.opmodel.dev/workload-type": "stateful"
}
```

**Workload type label:** Always set `"core.opmodel.dev/workload-type"` on `metadata.labels`. Use `"stateful"` for applications with persistent storage and `scaling: count: 1`.

**Scaling:** Stateful single-instance applications always set `scaling: count: 1` explicitly. Do not leave it to default — making the intent explicit prevents accidental scale-out that would corrupt a SQLite database.

**Update strategy:** An application that cannot run two instances at the same time (GPU workloads, applications with exclusive file locks) needs its old pod gone before the new one starts. The value that does this depends on the workload type:

- `"stateful"`: set `updateStrategy: type: "RollingUpdate"` with `scaling: count: 1`. A StatefulSet stops the old pod first. Kubernetes refuses `"Recreate"` on a StatefulSet.
- `"stateless"`: set `updateStrategy: type: "Recreate"`. A Deployment on `"RollingUpdate"` starts the new pod first.

**Graceful shutdown:** Add `traits_workload.#GracefulShutdown` and set `terminationGracePeriodSeconds` when the application needs time to finish in-flight work (streams, downloads, database flushes).

### Job and CronJob blueprints

For one-shot tasks (Configarr) use `blueprints_workload.#TaskWorkload` from the catalog instead of `resources_workload.#Container`. For scheduled tasks (Kometa) use `blueprints_workload.#ScheduledTaskWorkload` with `spec.scheduleCron`.

These blueprints compose the necessary traits internally — do not add `traits_workload.#Scaling` or `traits_network.#Expose` when using them.

### Exact object names

When a workload's rendered name is an external contract (a CNI failsafe matches on it, a mesh
discovery address embeds it), set it with `metadata: resourceName:` at component level and assert
it on `#names.resourceName`, the projection every transformer reads (every `catalogs/opm`
release from 4.0.0):

```cue
// istio_ambient/components_dataplane.cue
"istio-cni": {
    bp.#DaemonWorkload
    // ...
    metadata: resourceName: "istio-cni-node"
    spec: {...}
}

_cniResourceName: "\(#components["istio-cni"].#names.resourceName)" & "istio-cni-node"
```

`traits_workload.#ResourceName` (`spec.resourceName`) is retired: the catalog reads the trait for one
release behind a seam and then deletes it. Do not attach it.

The guard is concrete without an instance only because the override is explicit; a default-named
component's `#names` is incomplete under plain `cue vet` and the guard would pass vacuously, so
`task vet CONCRETE=true` is the gate for any module carrying one.

---

## 13. Module Identity

Every module carries a committed `identity` package (`identity/identity.cue`) holding the two values a release moves: `ModulePath` and `Version`. `module.cue` imports it as `id` and mirrors both as plain references; nothing else authors the path or the version.

```cue
// web_app/identity/identity.cue
package identity

ModulePath: "opmodel.dev/modules/web_app@v1"

// Version is the module's bare SemVer; its major must agree with ModulePath's.
// A concrete literal, never a defaulted disjunction: the kernel's loader gate
// requires a value, and core's #IdentityPackage (which publish unifies this
// package against) supplies the SemVer constraint.
Version: "1.0.1"
```

```cue
// web_app/module.cue
import id "opmodel.dev/modules/web_app/identity"

metadata: {
    name:       "web_app"
    modulePath: id.ModulePath
    version:    id.Version
}
```

**`Version` MUST be a concrete string literal.** Not `#VersionType | *"1.0.1"` (the form older scaffolds emitted) and not an open constraint. Two checks read it and they ask different questions: `opm module publish` / `vet` unify the package against `core.#IdentityPackage` and read the value through `String()`, which resolves a default, so the defaulted form passes publish; the kernel's loader shape gate (`library/opm/helper/loader/internal/shape`, run by `opm module build`, the registry loader and the operator at reconcile) asks `IsConcrete()`, which a defaulted disjunction fails. A module in the defaulted form publishes fine and then cannot be loaded by anything. The literal satisfies both.

**No local `#VersionType`.** The SemVer constraint is `core.#IdentityPackage`'s `Version!: #VersionType`, applied at publish, and `core.#Module` types `metadata.version` at load; a malformed literal is refused by both. A duplicate regex in `identity.cue` that nothing references is surface without a consumer.

**`identity/identity.cue` is written only by `opm module version set`** (the release workflow runs it over every module on the release PR; it is idempotent and rewrites the literal in place). Never hand-edit the version and never put a literal version in `module.cue`. The one-off move from the defaulted form to the literal (change `fleet-identity-version-literal`, 2026-08-28) was a shape edit, not a version edit.

**Moving a module to another major** of the same path uses `cue mod rename` first; the steps are in `references/branches-and-versioning.md`. **Moving a module to another path** (another repo, another domain) is three tool steps, not a hand edit. First fix the self-import in `module.cue` (`import id "<new-path-without-major>/identity"`; `grep -rl '<old-path>' --include=*.cue` must list only that file, since nothing else imports the identity package). Then run `opm mod init <new-path>@vN --dir ./<name> --yes`: against an existing tree this is repair mode, which realigns only the `module:` line of `cue.mod/module.cue` (the deps block is untouched) and `ModulePath` in `identity/identity.cue`, and refuses while any `.cue` file still imports the old path. Then `opm module version set <version> ./<name>` for the version the new line starts at, and `cue mod tidy` to prove the pins survived. The comments that explained the old major are the one hand edit; the values are never touched by hand. The 2026-09 move of the media and GPU fleet to `jacero.se/modules/<name>@v1` (change `move-media-gpu-modules-to-jacero`) used exactly this sequence.

---

## 14. Objects Rendered as Written

When no catalog member exists for a kind (a StorageClass, an APIService), a component embeds
`resources/v1alpha1.#Objects` (`v1alpha2` on catalog 5) and lists the objects under `spec.objects`. Each object renders as
written. Used by `metric_server` (APIService, ClusterRoles) and `linstor` (StorageClass).

```cue
// linstor/components.cue
import exp "opmodel.dev/catalogs/opm/resources/v1alpha1"

storageclasses: {
	exp.#Objects

	spec: objects: {
		for _scName, _sc in #config.storageClasses {
			(_scName): {
				apiVersion:    "storage.k8s.io/v1"
				kind:          "StorageClass"
				provisioner:   "linstor.csi.linbit.com"
				reclaimPolicy: _sc.reclaimPolicy
				// ...
			}
		}
	}
}
```

- The map key is the object's `metadata.name`. Nothing derives a name from the instance name, so
  use it where the name is an external contract: a claim's `storageClassName` is immutable, and an
  APIService is named after the API it serves.
- Cluster scope comes from the catalog's table of kinds. Do not set `metadata.namespace` on a
  cluster-scoped kind; the render refuses it. A kind outside the table needs `#scope`.
- It is not a `k8s-*` passthrough: it is the catalog member for exact-named objects. Use a
  catalog abstraction first (Principle III); reach for `#Objects` only when none exists.
- Instance delete and prune delete these objects. Say so in `DEPLOYMENT_NOTES.md` when a
  consumer depends on them (a default StorageClass, an APIService).

---

## 15. Vendored CRDs

A module that installs CustomResourceDefinitions it does not own (`k8up`, `cert_manager`,
`metallb`, `istio_ambient`, `linstor`) vendors them from the upstream release manifest.

- Keep the upstream YAML under `crds/`, as upstream ships it: one file per CRD, or the bundled
  manifest where upstream bundles them (`istio_ambient`).
- Convert it with `cue import` into `crds_data.cue`. The header of `crds_data.cue` names the
  upstream release and the command. Do not edit the file by hand; re-vendor on an upstream
  version bump.
- Map them in a component that embeds `res.#CRDs`, with the CRD name as the key of
  `spec.crds`. Copy the full `openAPIV3Schema`. A schema collapsed to
  `x-kubernetes-preserve-unknown-fields` leaves the API server validating nothing.
- Pin the CRD version to the version of the operator runtime that is installed beside them, and
  re-vendor them in the same step as an operator bump.
- OPM never deletes a CRD on instance delete or prune: the CRDs stay and are listed as left
  behind. Deleting a CRD deletes every object of its kind, so `DEPLOYMENT_NOTES.md` says to
  delete CRDs by hand only after the objects are gone, and never to run `kubectl delete -f` on
  the render.
- Stricter schemas than the ones live can reject existing objects on their next write. State
  what to check on the cluster before the first apply.

---

## Quick Reference

| Pattern | Where | Key construct |
|---------|-------|---------------|
| Container image | `module.cue` | `schemas.#Image & { repository: ..., tag: ..., digest: ... }` |
| Resource limits | `module.cue` | `resources?: schemas.#ResourceRequirementsSchema` |
| Sensitive field (interim) | `module.cue` | `string` field with a `// 0013:` marker; injected via `value:` in `components.cue` |
| Volume schema | `module.cue` | `#storageVolume: { mountPath, type, size?, storageClass?, server?, path? }` |
| Volume flattening | `components.cue` | `_allVolumes: { ... if optional !=_|_ { ... } }` |
| Volume rendering | `components.cue` | `for name, v in _allVolumes { if v.type == "pvc" { ... } }` |
| JSON config | `components.cue` | `"\(json.Marshal({ ... }))"` |
| TOML config | `components.cue` | `"\(toml.Marshal(#Schema & { ... }))"` |
| XML/INI config | `components.cue` | `"""...\(#config.field)..."""` |
| Optional guard | `components.cue` | `if #config.field != _|_ { ... }` |
| Private type | `module.cue` | `_#portSchema: uint & >0 & <=65535` |
| LSIO env vars | `components.cue` | `PUID`, `PGID`, `TZ`, optional `UMASK` |
| Init seed | `components.cue` | busybox `[ -f /config/file ] \|\| cp /seed/file /config/file` |
| Sidecar list | `components.cue` | `let _s = [if ... { {...} }]` + `list.Concat([...])` |
| Debug values | `module.cue` | `debugValues: { ... }` — concrete values for `cue vet -c` |
| Stateful label | `components.cue` | `metadata: labels: "core.opmodel.dev/workload-type": "stateful"` |
| Exact name | `components.cue` | `metadata: resourceName: "x"` + guard on `#names.resourceName`; never `tr.#ResourceName` |
| Module identity | `identity/identity.cue` | `Version: "x.y.z"` literal, no local `#VersionType`; `module.cue` mirrors `id.ModulePath` / `id.Version` |
| Objects as written | `components.cue` | `exp.#Objects` + `spec: objects: (name): {apiVersion, kind, ...}`; key = `metadata.name` |
| Vendored CRDs | `crds/`, `crds_data.cue`, `components.cue` | `cue import -l '#<group>_<plural>:'`; `res.#CRDs` with the full schema; CRDs survive instance delete |
