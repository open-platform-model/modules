## Context

`zot/module.cue`, `zot/components.cue` and the two texts beside them. Pattern in use from `DESIGN_PATTERNS.md`:
`debugValues` (11). The rendered objects keep their kinds, names and selectors.

## Goals / Non-Goals

**Goals:** a page that shows each caller what they can fetch; the same output as 1.1.0 without the new field.

**Non-Goals:** the scan for weak spots, a page on an address of its own, zot's `extensions` as a free field.

## Decisions

### One switch, and not zot's own settings

`extensions` as a free field would open metrics, a mirror and a scanner, which nobody has looked at here.

### The switch changes the default of `image`

The minimal build holds no page and starts all the same. So a switch without the full build would do nothing, and only the log of zot would say so.
An `image` that the operator names MUST win.

### The cookie of a login is for https alone

`secureSession` MUST be set together with the page. zot sees plain http behind a gateway and marks the cookie otherwise only
when it ends TLS itself.

### A login on the page outlives its user, and the notes say how to end it

zot keeps it for two hours, and no setting of this version is shorter. A new pod ends all of them. So the notes ask for one after a user was
taken out, and the module changes nothing by itself: it does not see when the Secret changes.

### No scan for weak spots

It fetches a large list from outside, again and again. Without `cve` in the settings zot says so in its log and fetches nothing.

### A switch for the databases, and no step for everybody

`cache.db` and `meta.db` are torn when they are copied in the middle of a write. The step takes both away at every start, because nothing in the
images of zot or of the step can tell a torn one. It is off by default: it would replace the pod of every instance, and takes the stars and counts of the page.

## Research & Decisions

### A backup of a running zot
**Context**: a backup copies the volume while zot writes.
**Explored**: both databases damaged by hand in eight ways. Eight copies of a volume while six programs published to it. 1500 images.
**Decision**: `freshDatabases`.
**Rationale**: four of the eight ways stop zot, for each of the two. None of the eight copies held a torn one, so it is rare. Without the databases zot
started on every copy, and had the last 60 images from before each copy whole, which are the ones most at risk. Those published during it can be missing. With 1500 images a start took 5.5 seconds in place of 1.5.

### What somebody without a login can learn
**Context**: the search has an interface of its own beside the page.
**Explored**: zot v2.1.24, full build, one open folder. All 27 questions of the interface about four closed repositories, without
a login: by name, tag, digest, config, layer, a layer shared with an open image, base and derived images, referrers. Each answer was
searched for names, tags, digests, sizes, authors and labels. As a control the same search ran over the answers to a publisher.
**Decision**: the page may be switched on beside closed repositories.
**Rationale**: nothing of a closed repository came through, not its existence either: a wrong name gets the same answer. The
counts hold the open ones alone.

### What the page can change
**Context**: whether it gives a way past `publishers` and `allowDelete`.
**Explored**: the interface's own list of what it can do, `DELETE` as each kind of user, the endpoints that the full build adds.
**Decision**: no further setting.
**Rationale**: the search only reads. Deleting was refused for all, without `allowDelete`. A user who logs in can mark repositories with a star, and
everybody who sees a repository sees how many stars it has.

### Memory
**Context**: an instance can have a limit.
**Explored**: 300 images, then 120 questions for everything.
**Decision**: no default for `resources`, as before.
**Rationale**: about 70 MiB at rest, 82 after the images, 108 after the questions. The minimal build took 45 on the same volume.

### The step from 1.1.0
**Context**: another build of zot opens the volume of the minimal one.
**Explored**: a test cluster with the controller: 1.1.0 with 11 images, then this version with the page on the same volume, behind a
gateway with TLS. Then back to the minimal build, in Docker.
**Decision**: no step by hand.
**Rationale**: every image was there as before, and came whole. Publishing and fetching went on as before with `oras`, `cue` and `opm`.

## Risks / Trade-offs

- [A user who was taken out fetches and publishes for up to two hours, with a login on the page from before] -> the README and the notes name it, and a new pod ends it.
- [The full build holds more code that answers without a login] -> off by default, and no extension beyond the two.
- [A login on the page fails on plain http] -> the README and the notes say so.
- [With `freshDatabases` the pod needs a second image, from Docker Hub] -> the README names it, and `initImage` takes another one.

## Durable decisions

- How the page is switched on and off, and what it leaves on the volume: `zot/DEPLOYMENT_NOTES.md`.
- Why the cookie is for https alone, and why there is no scan: the comments in `zot/components.cue`.
