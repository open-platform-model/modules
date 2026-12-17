module: "opmodel.dev/modules/k8up@v4"
language: {
	version: "v0.17.0"
}
source: {
	kind: "self"
}
deps: {
	"opmodel.dev/catalogs/opm@v4": {
		v: "v4.9.0"
	}
	"opmodel.dev/core@v1": {
		v: "v1.2.0"
	}
}
