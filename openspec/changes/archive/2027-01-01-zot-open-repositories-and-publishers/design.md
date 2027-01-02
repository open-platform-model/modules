## Context

`zot/module.cue`, `zot/components.cue` and the two texts beside them. Pattern in use from `DESIGN_PATTERNS.md`:
`debugValues` (11). The rendered objects keep their kinds, names and selectors.

## Goals / Non-Goals

**Goals:** open and closed repositories in one registry; a user who only fetches; the same output as 1.0.0 without the new fields.

**Non-Goals:** groups, rights for one user in one repository alone, a longer life for what lost its tag.

## Decisions

### Two fields, and not zot's own settings

zot's `accessControl` as a free field would let a typo open the registry. Two fields hold what a deployment needs, and closed is the default.

### Publishers are named, readers are not

zot adds `defaultPolicy` to what a name has. So a list of users who only read could not take the right to
publish away from them, and with `publishers` the default has to hold `read` alone.

### Each pattern holds all rights

For a repository zot takes one entry alone, so the entry of an open folder holds the rights of the users again.

### Patterns of one or two characters are refused

Of the patterns that fit, zot takes the longest, and the closed one is `"**"`.

### Patterns that open something else than they read are refused

`public/`, `/public/**` and `public//**` opened nothing. `public**` opened `publicx` and nothing below `public/`.
zot read `**open` as `*open`, and `public/**open/**` opened `public/xopen` and not `public/x/open`.
So `**` MUST stand alone between slashes, and no part may be empty or begin with a dot.

### No empty list of publishers

`publishers: []` MUST be refused. It could be read as "nobody" and as "not set".

## Research & Decisions

### Rights
**Context**: whether zot v2.1.24 keeps an open and a closed part apart.
**Explored**: without a login, as a reader and as a publisher: list, fetch, publish, move a tag, delete; a closed layer asked for through the open folder; the docker client.
**Decision**: `anonymousPolicy` on the open patterns, `policies` for the publishers.
**Rationale**: each call was answered as the README says. The list without a login holds only open repositories.

### Short patterns
**Context**: what happens when two patterns fit.
**Explored**: `*`, `a`, `ab`, `a*`, `abc` and `a/*`, each beside the closed `**`, eight calls each.
**Decision**: at least three characters, or `**`.
**Rationale**: one character never opened anything. Two characters opened in some calls and not in others.

### The time for one request
**Context**: an image of 1 GB broke off after 60 seconds on a test cluster, with `i/o timeout` in the log of zot.
**Explored**: zot v2.1.24 sets `http.readTimeout` and `http.writeTimeout` to 60 seconds when the settings name none (`pkg/cli/server/root.go`).
**Decision**: one optional value for both. Unset, the settings stay as in 1.0.0.
**Rationale**: with `1h` the same image went in in 195 seconds and came out whole in 174. A longer time for everybody would replace the pod of every instance.

## Risks / Trade-offs

- [A publisher is misspelled, and nobody hears of it] -> the README and the notes say what the 403 means.
- [A repository lands in the open folder by mistake] -> the name decides and nothing else, so it can be seen in the name.

## Durable decisions

- How `publishers` is set in a registry that runs, and what its refusals mean: `zot/DEPLOYMENT_NOTES.md`.
- Why short patterns are refused, and that `defaultPolicy` adds to a name's rights: the comments in `zot/module.cue` and `zot/components.cue`.
