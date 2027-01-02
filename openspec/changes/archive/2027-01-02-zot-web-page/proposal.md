## Why

Who wants to know what lies in a registry of the zot module has to ask its API. zot has a web page for that, and the
module runs the build without it.

## What Changes

**`zot/` (release class `feat:`):**

- `webPage`: a page to look through the images and search them, on the same port. Off by default.
- With it the image is the full build of the same version, and the cookie of a login on the page is for https alone.
- `freshDatabases`: a step before zot that takes its own databases away. zot makes them anew, and does not start with a torn one. Off by default.
- Without them the module renders the same as 1.1.0, so no pod is replaced for it.

No path major moves.

**Not included:** the scan for weak spots, metrics, and keys for programs.

## User stories

- As an End-user, I want to see in a browser which images and versions there are, so that I need no command for it.
- As an End-user with closed repositories, I want the page to name them only to who can fetch them, so that I can switch it on.
- As an End-user with a backup, I want zot to start on what it brings back, so that nobody has to know its files.
- As an End-user of 1.1.0, I want nothing to change when I take the new version, so that I can take it without a look.

## Before / After

**Before**

```cue
#config: image: repository: string | *"ghcr.io/project-zot/zot-minimal"
```

**After**

```cue
#config: {
	webPage:        bool | *false
	freshDatabases: bool | *false
	initImage: {...} // busybox, for that step
	image: repository: string | *"ghcr.io/project-zot/zot-minimal" // with webPage: ghcr.io/project-zot/zot
}
```

zot's settings get this with `webPage: true`:

```json
{"http": {"auth": {"secureSession": true}}, "extensions": {"search": {"enable": true}, "ui": {"enable": true}}}
```

## Catalog contract

`opmodel.dev/core@v1` v1.2.0 and `opmodel.dev/catalogs/opm@v5` v5.0.0, as before. No `task deps:update` is
needed first, and no new catalog member.

## Impact

- `zot/`: `feat:`. No other module directory is touched.
- An operator of 1.1.0 has nothing to do. With the page, zot takes about 70 MiB of memory at rest in place of 30.

## Enhancement

None.
