// Package metric_server defines the Kubernetes Metrics Server module.
// Deploys the metrics-server Deployment, its Service, ServiceAccount, RBAC and
// the v1beta1.metrics.k8s.io APIService that registers the metrics API with the
// Kubernetes aggregation layer, so `kubectl top` and HorizontalPodAutoscaler
// work:
// - module.cue:     metadata and config schema
// - components.cue: component definitions (catalog blueprints, traits, the
//                   role resource and the v1alpha1 #Objects resource)
//
// Upstream: https://github.com/kubernetes-sigs/metrics-server
// Pinned upstream release: v0.8.1.
//
// Exact names: the Deployment, Service and ServiceAccount are all named
// `metrics-server`, and the APIService and RBAC objects carry their upstream
// names. A cluster serves one v1beta1.metrics.k8s.io APIService, so the module
// supports one instance per cluster and the names do not embed the instance name.
//
// Namespace: the APIService points at the Service in the instance namespace
// (read from the runtime context). The extension-apiserver-authentication
// Role is always created in kube-system, where that ConfigMap lives. Upstream
// installs into kube-system, which is the usual choice.
package metric_server

import (
	id "opmodel.dev/modules/metric_server/identity"
	m "opmodel.dev/core@v2"
	res "opmodel.dev/catalogs/opm/resources/v1beta1"
)

// Module definition
m.#Module

// Module metadata — modulePath is the COMPLETE CUE module path including the
// major, byte-identical to cue.mod's module field and identity/identity.cue;
// fqn/registryPath/uuid derive from it.
metadata: {
	name:        "metric_server"
	modulePath:  id.ModulePath
	version:     id.Version
	description: "Kubernetes Metrics Server: the resource metrics API behind kubectl top and HorizontalPodAutoscaler"
}

// Schema only. Defaults equal the upstream manifest (v0.8.1).
#config: {
	// Image configuration for the metrics-server container.
	image: res.#Image & {
		// Full image repository path including registry.
		// Override to use a private mirror.
		repository: string | *"registry.k8s.io/metrics-server/metrics-server"
		// metrics-server release tag. See https://github.com/kubernetes-sigs/metrics-server/releases.
		tag:    string | *"v0.8.1"
		digest: string | *""
	}

	// Number of metrics-server replicas. Two or more give a highly available
	// metrics API; all replicas serve the same Service.
	replicas: int & >=1 | *1

	// Skip verification of the kubelet serving certificate when scraping
	// kubelets (--kubelet-insecure-tls). Upstream does not set the flag. Turn it
	// on for clusters whose kubelets use self-signed serving certificates (home
	// labs, bare metal); the scrape still authenticates with a bearer token, but
	// a man in the middle on the node network could read it.
	kubeletInsecureTLS: bool | *false

	// How often metrics-server scrapes each kubelet (--metric-resolution).
	// Upstream default is 15s; raise it to reduce load on large clusters.
	metricResolution: string & =~"^[0-9]+(ms|s|m)$" | *"15s"

	// Resource requests and limits for the container. Requests default to the
	// upstream manifest (cpu 100m, memory 200Mi); upstream sets no limits.
	resources: res.#ResourceRequirementsSchema & {
		requests: {
			cpu:    number | string | *"100m"
			memory: number | string | *"200Mi"
		}
	}
}

// debugValues exercises the full #config surface for local `cue vet` / `cue eval`.
debugValues: {
	image: {
		repository: "registry.k8s.io/metrics-server/metrics-server"
		tag:        "v0.8.1"
		digest:     ""
		pullPolicy: "IfNotPresent"
	}
	replicas:           2
	kubeletInsecureTLS: true
	metricResolution:   "30s"
	resources: {
		requests: {
			cpu:    "100m"
			memory: "200Mi"
		}
		limits: {
			cpu:    "200m"
			memory: "256Mi"
		}
	}
}
