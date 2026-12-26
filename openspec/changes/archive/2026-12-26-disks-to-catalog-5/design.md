## Context

`ntfy/` and `seafile/` only. The recipe of `references/branches-and-versioning.md`, "Move a module
to catalog 5", applies with no change.

## Goals / Non-Goals

**Goals:** the rendered change is the disk and `serviceAccount: ""`; labels follow version and path.

**Non-Goals:** other modules, settings, defaults.

## Decisions

As for `gotify`: path and version by tools, `DEPLOYMENT_NOTES.md` per module.

## Libraries

`opmodel.dev/catalogs/opm@v5` 5.0.0 replaces `@v4` 4.9.0.

## Docs

`DEPLOYMENT_NOTES.md` and `README.md` of each module.

## Risks / Trade-offs

- [seafile has two disks] -> its notes say to move both before the apply.

## Durable decisions

- Operator steps: `ntfy/DEPLOYMENT_NOTES.md`, `seafile/DEPLOYMENT_NOTES.md`.
