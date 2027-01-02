## Why

Today the zot module knows two kinds of callers: those without a login, and those with one, who can all
publish. So a registry is open as a whole or closed as a whole, and a program that only has to fetch holds a
password that can overwrite everything. zot itself can do better, and the module hides it.

## What Changes

**`zot/` (release class `feat:`):**

- `anonymousRepositories`: patterns such as `"public/**"`. Everybody who reaches the registry can list and
  fetch these without a login. All others stay closed.
- `publishers`: the users who can publish. All other users of the Secret can only fetch.
- Patterns that zot would not treat as they read are refused: see `design.md`.
- `requestTimeout`: the time that one request may take. zot cuts off after 60 seconds by itself, in the middle of a layer.
- All three are optional. Without them the module renders the same settings as 1.0.0, so no pod is replaced for them.

No path major moves.

**Not included:** rights for one user in one repository alone, and keeping what lost its tag.

## User stories

- As an End-user, I want to open one folder to everybody and keep the rest closed, so that one registry serves both.
- As an End-user, I want a login that only fetches, so that a cluster holds no password that can change an image.
- As an End-user of 1.0.0, I want nothing to change when I take the new version, so that I can take it without a look.
- As an End-user with a slow line, I want a large image to come whole, so that I can use the registry from there.

## Before / After

**Before**

```cue
#config: {
	anonymousRead: bool | *false
	allowDelete:   bool | *false
}
```

**After**

```cue
#config: {
	anonymousRead: bool | *false
	anonymousRepositories?: [...] // "**", or a pattern of at least three characters such as "public/**"
	publishers?: [_#user, ..._#user] // a name without a colon or a space
	allowDelete: bool | *false
	requestTimeout?: string // "1h"
}
```

zot's settings with `anonymousRepositories: ["public/**"]` and `publishers: ["publisher"]`:

```json
{"repositories": {
  "**":        {"policies": [{"users": ["publisher"], "actions": ["read", "create", "update"]}], "defaultPolicy": ["read"]},
  "public/**": {"policies": [{"users": ["publisher"], "actions": ["read", "create", "update"]}], "defaultPolicy": ["read"], "anonymousPolicy": ["read"]}
}}
```

## Catalog contract

`opmodel.dev/core@v1` v1.2.0 and `opmodel.dev/catalogs/opm@v5` v5.0.0, as before. No `task deps:update` is
needed first, and no new catalog member.

## Impact

- `zot/`: `feat:`. No other module directory is touched.
- An operator of 1.0.0 has nothing to do. To set `publishers` in a registry that runs, they first look who publishes today.

## Enhancement

None.
