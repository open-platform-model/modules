## Context

The recipe of `references/branches-and-versioning.md`, without the path major steps.

## Goals / Non-Goals

**Goals:** imports and pins only.

**Non-Goals:** versions, settings, defaults, modules with a disk.

## Decisions

Proof: each module is rendered from its debug values and compared with the published version and
with a build of the old tree on catalog 4.11.0.

## Libraries

`opmodel.dev/catalogs/opm@v5` 5.0.0 replaces `@v4` 4.9.0.

## Docs

The README of each module.

## Risks / Trade-offs

- [A Platform without catalog 5] -> the new version is refused; the README says so.

## Durable decisions

None.
