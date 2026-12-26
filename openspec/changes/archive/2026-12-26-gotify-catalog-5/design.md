## Context

`gotify/` only, plus root documents. CI and the release workflow install opm 1.0.0-beta.17.

## Goals / Non-Goals

**Goals:** the rendered change from catalog 4 to 5 is the disk only; label values follow the new
module version and path.

**Non-Goals:** other modules; a change of the release workflow or of the opm pin.

## Decisions

- `identity/identity.cue` is written by `opm mod init` (path) and `opm module version set`
  (version). The path major and the version major must agree, so this change writes 4.0.0.
  release-please computes the same version from `feat!` and keeps the manifest and the changelog.
- Consequence: the publish sweep publishes 4.0.0 when this change merges, before the release PR.

## Research & Decisions

### Moving a path major

**Context**: `opm mod init` refuses to move a path while a file imports the module itself.
**Explored**: with a major-less self-import, and with the new major in the import: refused.
**Decision**: `cue mod rename` first, then `opm mod init` to realign the identity.
**Rationale**: the rename moves the module line and the self-imports together.

## Libraries

`opmodel.dev/catalogs/opm@v5` 5.0.0 replaces `@v4` 4.9.0.

## Docs

`gotify/DEPLOYMENT_NOTES.md`, `gotify/README.md`, `AGENTS.md`, `README.md`,
`references/branches-and-versioning.md`, `DESIGN_PATTERNS.md`, `GLOSSARY.md`, `CONTEXT.md`.

## Risks / Trade-offs

- [An operator upgrades without the disk move] -> the CLI and the controller 1.5.0 refuse; the
  notes require them.

## Durable decisions

- How a module moves to another catalog major: `references/branches-and-versioning.md`.
- Both catalog majors live on `main`: `AGENTS.md`.
- Operator steps for gotify: `gotify/DEPLOYMENT_NOTES.md`.
