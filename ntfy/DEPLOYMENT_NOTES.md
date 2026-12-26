# ntfy deployment notes

## Upgrade from 3.x to 4.0.0 (catalog 5)

Version 4.0.0 uses catalog 5. With `storage.data.type: "pvc"` (the default), the new version uses
another claim. You must move the disk, or ntfy cannot keep its data: the message cache, the auth
database and the attachments. With `emptyDir` or `nfs` there is no disk to move.

Follow [Move to catalog 5](https://open-platform-model.github.io/opmodel.dev/v1.5/docs/authoring/move-to-catalog-5/).

### Before the upgrade

1. Use the `opm` CLI 1.5.0 or newer, and the controller 1.5.0 or newer where you use it.
2. Where you have a Platform, make it serve catalog 5 (`opmodel.dev/catalogs/opm@v5` 5.0.0) and
   keep catalog 4. The page tells you how.
3. Make a backup of the data.

### Names for this module

| | Name |
| --- | --- |
| StatefulSet (`STS`) | `<instance>-ntfy` |
| Volume (`VOL`) | `data` |
| Claim before (`OLD`) | `<instance>-ntfy-data` |
| Claim after (`NEW`) | `data-<instance>-ntfy-0` |

A StatefulSet name of more than 54 characters needs one more step. The page tells you which.

### The module path changes

The path is `opmodel.dev/modules/ntfy@v4`. Change it at the step of the page that applies the new
version. Your values do not change.

- `ModuleInstance` of the controller:

  ```yaml
  spec:
    module:
      path: opmodel.dev/modules/ntfy@v4
      version: v4.0.0
  ```

- Instance package of the CLI: change the major in the import of the module to `@v4`. Then run, in
  the folder of the package:

  ```bash
  export CUE_REGISTRY='opmodel.dev=ghcr.io/open-platform-model,registry.cue.works'
  cue mod get opmodel.dev/modules/ntfy@v4.0.0
  cue mod tidy
  ```
