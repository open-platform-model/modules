# Changelog

## [2.3.0](https://github.com/open-platform-model/modules/compare/modules/istio_ambient/v2.2.0...modules/istio_ambient/v2.3.0) (2026-12-27)


### Features

* **istio_ambient:** move to Istio 1.32.0 ([#105](https://github.com/open-platform-model/modules/issues/105)) ([e6bc7be](https://github.com/open-platform-model/modules/commit/e6bc7be5165f00c307ff0dc13a3a068bd4dde644))

## [2.2.0](https://github.com/open-platform-model/modules/compare/modules/istio_ambient/v2.1.0...modules/istio_ambient/v2.2.0) (2026-12-26)


### Features

* move the modules without a disk to catalog 5 ([#100](https://github.com/open-platform-model/modules/issues/100)) ([ab9b369](https://github.com/open-platform-model/modules/commit/ab9b3693d5d1ff32a9a93bf794f0c006f0c08d9c))

## [2.1.0](https://github.com/open-platform-model/modules/compare/modules/istio_ambient/v2.0.6...modules/istio_ambient/v2.1.0) (2026-12-17)


### Features

* **deps:** build the modules on core 1.2.0 ([#87](https://github.com/open-platform-model/modules/issues/87)) ([6bf7ee8](https://github.com/open-platform-model/modules/commit/6bf7ee8b9265a416d3297a62aae5387103733be1))

## [2.0.6](https://github.com/open-platform-model/modules/compare/modules/istio_ambient/v2.0.5...modules/istio_ambient/v2.0.6) (2026-12-11)


### Bug Fixes

* **deps:** bump core, catalogs/opm, app images and workflow actions ([#61](https://github.com/open-platform-model/modules/issues/61)) ([cc2a4d4](https://github.com/open-platform-model/modules/commit/cc2a4d4e606cd1f21e85a1b5b7f93512eb813fb4))

## [2.0.5](https://github.com/open-platform-model/modules/compare/modules/istio_ambient/v2.0.4...modules/istio_ambient/v2.0.5) (2026-09-30)


### Bug Fixes

* **deps:** bump catalog pin to opm 4.3.1 ([0e03fa9](https://github.com/open-platform-model/modules/commit/0e03fa9685f2b060a5ddf7afc1bf324a352bf486))
* **deps:** bump catalogs/opm to 4.4.3 ([16e5f87](https://github.com/open-platform-model/modules/commit/16e5f87d3ce64e3fb48f6d017e15eadf5f27abfa))
* **deps:** bump core to 2.0.0-alpha.10 and catalogs/opm to 4.4.0 ([7bbc831](https://github.com/open-platform-model/modules/commit/7bbc83139671defa8cc7c815e5f34ac61b3ec0bf))
* **deps:** bump core to v2.0.0-alpha.12 and catalogs/opm to 4.4.1 ([77da17f](https://github.com/open-platform-model/modules/commit/77da17fa5d876505622f7b179479285d7e94873d))
* **deps:** bump core to v2.0.0-alpha.13 and catalogs/opm to 4.4.2 ([f74cbb8](https://github.com/open-platform-model/modules/commit/f74cbb8c789e5a2788468a8688087d82ad70c75e))
* **deps:** bump core to v2.0.0-beta.1 and catalogs/opm to 4.4.4 ([#51](https://github.com/open-platform-model/modules/issues/51)) ([718bb78](https://github.com/open-platform-model/modules/commit/718bb78582d1d7e66708ad63434c86abbe423d95))

## [2.0.4](https://github.com/open-platform-model/modules/compare/modules/istio_ambient/v2.0.3...modules/istio_ambient/v2.0.4) (2026-09-14)


### Bug Fixes

* **deps:** bump core to v2.0.0-alpha.9 and catalogs/opm to v4.1.0 ([3c9bd2c](https://github.com/open-platform-model/modules/commit/3c9bd2c70e482e0d297de4124eb5dde7258a712f))
* **deps:** bump core to v2.0.0-alpha.9 and catalogs/opm to v4.1.0 ([6cd0c4e](https://github.com/open-platform-model/modules/commit/6cd0c4edaa66cd6ea4c54c0665f8494d1c25cae9))

## [2.0.3](https://github.com/open-platform-model/modules/compare/modules/istio_ambient/v2.0.2...modules/istio_ambient/v2.0.3) (2026-08-31)


### Bug Fixes

* **deps:** cross fleet to catalogs/opm v4.0.0 ([34509ec](https://github.com/open-platform-model/modules/commit/34509eccf8218781bcfae85707b6937e6e8c6159))

## [2.0.2](https://github.com/open-platform-model/modules/compare/modules/istio_ambient/v2.0.1...modules/istio_ambient/v2.0.2) (2026-08-28)


### Bug Fixes

* **deps:** bump catalogs/opm to v2.0.0-alpha.7 across the fleet ([0172d60](https://github.com/open-platform-model/modules/commit/0172d60f9fee39a9367375955f02f7d6f70c1703))
* **identity:** declare identity.Version as a concrete literal ([37c4a31](https://github.com/open-platform-model/modules/commit/37c4a316a22112a3dc41fb37ccd75c17e92b6440))
* **identity:** declare identity.Version as a concrete literal ([00e799a](https://github.com/open-platform-model/modules/commit/00e799aa3b8633591eeb9b3f635731b8adf49a86))
* **istio_ambient:** set exact workload names via metadata.resourceName ([ecff128](https://github.com/open-platform-model/modules/commit/ecff128aadd55615c104b5a357132d6a658aeef5))
* **istio_ambient:** set exact workload names via metadata.resourceName ([0c0cbc4](https://github.com/open-platform-model/modules/commit/0c0cbc4b4ac7f05187461d08c98279e094ee5959))

## [2.0.1](https://github.com/open-platform-model/modules/compare/modules/istio_ambient/v2.0.0...modules/istio_ambient/v2.0.1) (2026-08-18)


### Bug Fixes

* **modules:** derive metadata.modulePath and version from the identity package ([4af31ff](https://github.com/open-platform-model/modules/commit/4af31ff6db713c2a1e19b7456bd276b32bd6bd37))
* **modules:** derive metadata.modulePath and version from the identity package ([a874773](https://github.com/open-platform-model/modules/commit/a874773337e690d30c4e39a996ebab7bcb0886fc))
