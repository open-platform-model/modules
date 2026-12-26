# Changelog

## [4.0.0](https://github.com/open-platform-model/modules/compare/modules/gotify/v3.1.1...modules/gotify/v4.0.0) (2026-12-26)


### ⚠ BREAKING CHANGES

* **gotify:** the module path is `opmodel.dev/modules/gotify@v4`, the Platform must have catalog 5, and a `pvc` disk must be moved. Read `gotify/DEPLOYMENT_NOTES.md` first.

### Features

* **gotify:** move to catalog 5 ([#98](https://github.com/open-platform-model/modules/issues/98)) ([4d85dc9](https://github.com/open-platform-model/modules/commit/4d85dc9ea80254ffc7053ec3a26ba55457aede62))

## [3.1.1](https://github.com/open-platform-model/modules/compare/modules/gotify/v3.1.0...modules/gotify/v3.1.1) (2026-12-23)


### Bug Fixes

* use an update strategy that a statefulset accepts ([#94](https://github.com/open-platform-model/modules/issues/94)) ([d828ac2](https://github.com/open-platform-model/modules/commit/d828ac2583a728f6603ff4d75a70b541d89e1ac8))

## [3.1.0](https://github.com/open-platform-model/modules/compare/modules/gotify/v3.0.3...modules/gotify/v3.1.0) (2026-12-17)


### Features

* **deps:** build the modules on core 1.2.0 ([#87](https://github.com/open-platform-model/modules/issues/87)) ([6bf7ee8](https://github.com/open-platform-model/modules/commit/6bf7ee8b9265a416d3297a62aae5387103733be1))

## [3.0.3](https://github.com/open-platform-model/modules/compare/modules/gotify/v3.0.2...modules/gotify/v3.0.3) (2026-12-11)


### Bug Fixes

* **deps:** bump core, catalogs/opm, app images and workflow actions ([#61](https://github.com/open-platform-model/modules/issues/61)) ([cc2a4d4](https://github.com/open-platform-model/modules/commit/cc2a4d4e606cd1f21e85a1b5b7f93512eb813fb4))

## [3.0.2](https://github.com/open-platform-model/modules/compare/modules/gotify/v3.0.1...modules/gotify/v3.0.2) (2026-09-30)


### Bug Fixes

* **deps:** bump catalog pin to opm 4.3.1 ([0e03fa9](https://github.com/open-platform-model/modules/commit/0e03fa9685f2b060a5ddf7afc1bf324a352bf486))
* **deps:** bump catalogs/opm to 4.4.3 ([16e5f87](https://github.com/open-platform-model/modules/commit/16e5f87d3ce64e3fb48f6d017e15eadf5f27abfa))
* **deps:** bump core to 2.0.0-alpha.10 and catalogs/opm to 4.4.0 ([7bbc831](https://github.com/open-platform-model/modules/commit/7bbc83139671defa8cc7c815e5f34ac61b3ec0bf))
* **deps:** bump core to v2.0.0-alpha.12 and catalogs/opm to 4.4.1 ([77da17f](https://github.com/open-platform-model/modules/commit/77da17fa5d876505622f7b179479285d7e94873d))
* **deps:** bump core to v2.0.0-alpha.13 and catalogs/opm to 4.4.2 ([f74cbb8](https://github.com/open-platform-model/modules/commit/f74cbb8c789e5a2788468a8688087d82ad70c75e))
* **deps:** bump core to v2.0.0-beta.1 and catalogs/opm to 4.4.4 ([#51](https://github.com/open-platform-model/modules/issues/51)) ([718bb78](https://github.com/open-platform-model/modules/commit/718bb78582d1d7e66708ad63434c86abbe423d95))

## [3.0.1](https://github.com/open-platform-model/modules/compare/modules/gotify/v3.0.0...modules/gotify/v3.0.1) (2026-09-14)


### Bug Fixes

* **deps:** bump core to v2.0.0-alpha.9 and catalogs/opm to v4.1.0 ([3c9bd2c](https://github.com/open-platform-model/modules/commit/3c9bd2c70e482e0d297de4124eb5dde7258a712f))
* **deps:** bump core to v2.0.0-alpha.9 and catalogs/opm to v4.1.0 ([6cd0c4e](https://github.com/open-platform-model/modules/commit/6cd0c4edaa66cd6ea4c54c0665f8494d1c25cae9))

## [3.0.0](https://github.com/open-platform-model/modules/compare/modules/gotify/v2.1.1...modules/gotify/v3.0.0) (2026-08-31)


### ⚠ BREAKING CHANGES

* **gotify:** drop legacy #Secret for admin password and db connection

### Features

* **gotify:** drop legacy #Secret for admin password and db connection ([3ade1bc](https://github.com/open-platform-model/modules/commit/3ade1bca3c1eea08eb698861b1aaba6347dce341))


### Bug Fixes

* **deps:** cross fleet to catalogs/opm v4.0.0 ([34509ec](https://github.com/open-platform-model/modules/commit/34509eccf8218781bcfae85707b6937e6e8c6159))

## [2.1.1](https://github.com/open-platform-model/modules/compare/modules/gotify/v2.1.0...modules/gotify/v2.1.1) (2026-08-28)


### Bug Fixes

* **deps:** bump catalogs/opm to v2.0.0-alpha.7 across the fleet ([0172d60](https://github.com/open-platform-model/modules/commit/0172d60f9fee39a9367375955f02f7d6f70c1703))
* **identity:** declare identity.Version as a concrete literal ([37c4a31](https://github.com/open-platform-model/modules/commit/37c4a316a22112a3dc41fb37ccd75c17e92b6440))
* **identity:** declare identity.Version as a concrete literal ([00e799a](https://github.com/open-platform-model/modules/commit/00e799aa3b8633591eeb9b3f635731b8adf49a86))
* **istio_ambient:** set exact workload names via metadata.resourceName ([ecff128](https://github.com/open-platform-model/modules/commit/ecff128aadd55615c104b5a357132d6a658aeef5))

## [2.1.0](https://github.com/open-platform-model/modules/compare/modules/gotify/v2.0.0...modules/gotify/v2.1.0) (2026-08-18)


### Features

* **gotify:** port the gotify module to the v2 line ([1b5b205](https://github.com/open-platform-model/modules/commit/1b5b20578d4a4317cae2a914b5cba0a778abcce7))
* **ntfy:** port the ntfy module to the v2 line ([41293fb](https://github.com/open-platform-model/modules/commit/41293fb7c76641e88e3d9e14414389aedb8e0c92))


### Bug Fixes

* **modules:** derive metadata.modulePath and version from the identity package ([4af31ff](https://github.com/open-platform-model/modules/commit/4af31ff6db713c2a1e19b7456bd276b32bd6bd37))
* **modules:** derive metadata.modulePath and version from the identity package ([a874773](https://github.com/open-platform-model/modules/commit/a874773337e690d30c4e39a996ebab7bcb0886fc))
