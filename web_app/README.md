# web_app

A minimal stateless web application: one Deployment and one Service. It exists to test the render
of a module.

**Catalog 5:** from this version, a cluster with a `Platform` must have catalog 5
(`opmodel.dev/catalogs/opm@v5`) in it, and the controller must be 1.5.0 or newer. Without catalog 5
the new version is refused, and the application keeps running.
