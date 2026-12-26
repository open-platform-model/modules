module: "opmodel.dev/modules/metric_server@v1"
language: {
	version: "v0.17.0"
}
source: {
	kind: "self"
}
deps: {
	"cue.dev/x/k8s.io@v0": {
		v: "v0.12.0"
	}
	"opmodel.dev/catalogs/opm@v5": {
		v: "v5.0.0"
	}
	"opmodel.dev/core@v1": {
		v: "v1.2.0"
	}
}
