// Components for the metrics-server module.
//
// Three components:
//   server       — metrics-server Deployment, Service and ServiceAccount
//   rbac         — ClusterRole + ClusterRoleBinding `system:metrics-server`
//   registration — the objects that make the aggregated API usable: the
//                  v1beta1.metrics.k8s.io APIService, the
//                  system:aggregated-metrics-reader ClusterRole, and the two
//                  bindings to the built-in auth-delegator ClusterRole and
//                  extension-apiserver-authentication-reader Role
//
// Rendered as upstream v0.8.1 names them: no object name carries the
// instance name, because a cluster has one metrics API.
package metric_server

import (
	"list"

	bp "opmodel.dev/catalogs/opm/blueprints/v1beta1"
	res "opmodel.dev/catalogs/opm/resources/v1beta1"
	tr "opmodel.dev/catalogs/opm/traits/v1beta1"
	exp "opmodel.dev/catalogs/opm/resources/v1alpha1"
)

// The scrape flags upstream sets, then the optional ones from #config.
_args: list.Concat([
	[
		"--cert-dir=/tmp",
		"--secure-port=10250",
		"--kubelet-preferred-address-types=InternalIP,ExternalIP,Hostname",
		"--kubelet-use-node-status-port",
		"--metric-resolution=\(#config.metricResolution)",
	],
	[if #config.kubeletInsecureTLS {"--kubelet-insecure-tls"}],
])

// Re-declared on purpose: a field of the embedded m.#Module is not in lexical
// scope here, and declaring the slot makes the references below resolve to the
// value core computes. The APIService and the RBAC subjects need the namespace
// the instance deploys into.
#ctx: instance: namespace: string

#components: {

	/////////////////////////////////////////////////////////////////
	//// Server — metrics-server Deployment, Service, ServiceAccount
	////
	//// Scrapes the kubelet resource endpoint on every node and serves
	//// the aggregated metrics.k8s.io API on 10250 behind a Service on
	//// 443 (the port the APIService targets by default).
	////
	//// Runs as non-root uid 1000 with a read-only root filesystem and
	//// no capabilities. /tmp is an emptyDir because metrics-server
	//// writes its self-signed serving certificate there.
	/////////////////////////////////////////////////////////////////

	server: {
		bp.#StatelessWorkload
		res.#Volumes
		res.#ServiceAccount
		tr.#Expose
		tr.#WorkloadIdentity
		tr.#PodScheduling

		// Exact name: the APIService names this Service, and the
		// Deployment, Service and ServiceAccount share it as upstream does.
		metadata: resourceName: "metrics-server"

		spec: {
			statelessWorkload: {
				scaling: count: #config.replicas
				restartPolicy: "Always"
				updateStrategy: {
					type: "RollingUpdate"
					rollingUpdate: maxUnavailable: 0
				}

				container: {
					name: "metrics-server"
					image: {
						repository: #config.image.repository
						tag:        #config.image.tag
						digest:     #config.image.digest
						pullPolicy: #config.image.pullPolicy
					}

					args: _args

					resources: #config.resources

					ports: https: {
						name:       "https"
						targetPort: 10250
						protocol:   "TCP"
					}

					// /tmp is writable for the self-signed serving certificate.
					volumeMounts: "tmp-dir": spec.volumes."tmp-dir" & {
						mountPath: "/tmp"
					}

					// Secure port accepts connections. Upstream probes /readyz and
					// /livez over HTTPS; the catalog probe schema has no scheme
					// field yet, so these are TCP checks on the same port.
					readinessProbe: {
						tcpSocket: port: 10250
						initialDelaySeconds: 20
						periodSeconds:       10
						failureThreshold:    3
					}
					livenessProbe: {
						tcpSocket: port: 10250
						periodSeconds:    10
						failureThreshold: 3
					}

					// Matches the upstream container security context.
					securityContext: {
						allowPrivilegeEscalation: false
						readOnlyRootFilesystem:   true
						runAsNonRoot:             true
						runAsUser:                1000
						capabilities: drop: ["ALL"]
						seccompProfile: type: "RuntimeDefault"
					}
				}
			}

			volumes: "tmp-dir": {
				name:     "tmp-dir"
				readOnly: false
				emptyDir: {}
			}

			// Service name and port pair: 443 on the Service, 10250 on the pod.
			expose: {
				name: "metrics-server"
				type: "ClusterIP"
				ports: https: statelessWorkload.container.ports.https & {
					exposedPort: 443
				}
			}

			// The trait wires the pod's serviceAccountName; the resource emits
			// the object. Both are needed, and the RBAC subjects name it.
			workloadIdentity: {
				name:           "metrics-server"
				automountToken: true
			}
			serviceAccount: {
				name:           "metrics-server"
				automountToken: true
			}

			// Upstream schedules on Linux nodes only and keeps the metrics API
			// from being evicted ahead of ordinary workloads.
			podScheduling: {
				nodeSelector: "kubernetes.io/os": "linux"
				priorityClassName: "system-cluster-critical"
			}
		}
	}

	/////////////////////////////////////////////////////////////////
	//// RBAC — system:metrics-server ClusterRole + ClusterRoleBinding
	////
	//// Read pods and nodes for discovery, and read the kubelet
	//// resource endpoints.
	/////////////////////////////////////////////////////////////////

	rbac: {
		res.#Role

		spec: role: {
			name:  "system:metrics-server"
			scope: "cluster"

			rules: [
				{
					apiGroups: [""]
					resources: ["nodes/metrics"]
					verbs: ["get"]
				},
				{
					apiGroups: [""]
					resources: ["pods", "nodes"]
					verbs: ["get", "list", "watch"]
				},
				{
					apiGroups: [""]
					resources: ["nodes/stats"]
					verbs: ["get"]
				},
			]

			subjects: [{name: "metrics-server"}]
		}
	}

	/////////////////////////////////////////////////////////////////
	//// Registration — the aggregated API and its authn/authz wiring
	////
	//// Objects are rendered exactly as written, so the names are the
	//// upstream ones and the bindings point at the built-in roles
	//// instead of copies of their rules.
	/////////////////////////////////////////////////////////////////

	registration: {
		exp.#Objects

		let _subject = {
			kind:      "ServiceAccount"
			name:      "metrics-server"
			namespace: #ctx.instance.namespace
		}

		spec: objects: {
			// Registers the metrics API with the aggregation layer. Without it
			// kubectl top and HorizontalPodAutoscaler have no metrics.
			"v1beta1.metrics.k8s.io": {
				apiVersion: "apiregistration.k8s.io/v1"
				kind:       "APIService"
				spec: {
					group:                 "metrics.k8s.io"
					version:               "v1beta1"
					groupPriorityMinimum:  100
					versionPriority:       100
					insecureSkipTLSVerify: true
					service: {
						name:      "metrics-server"
						namespace: #ctx.instance.namespace
					}
				}
			}

			// Lets cluster users read pod and node metrics: aggregated into the
			// built-in admin, edit and view roles.
			"system:aggregated-metrics-reader": {
				apiVersion: "rbac.authorization.k8s.io/v1"
				kind:       "ClusterRole"
				metadata: labels: {
					"rbac.authorization.k8s.io/aggregate-to-admin": "true"
					"rbac.authorization.k8s.io/aggregate-to-edit":  "true"
					"rbac.authorization.k8s.io/aggregate-to-view":  "true"
				}
				rules: [{
					apiGroups: ["metrics.k8s.io"]
					resources: ["pods", "nodes"]
					verbs: ["get", "list", "watch"]
				}]
			}

			// Delegates authentication and authorization of API requests to the
			// API server (tokenreviews, subjectaccessreviews).
			"metrics-server:system:auth-delegator": {
				apiVersion: "rbac.authorization.k8s.io/v1"
				kind:       "ClusterRoleBinding"
				roleRef: {
					apiGroup: "rbac.authorization.k8s.io"
					kind:     "ClusterRole"
					name:     "system:auth-delegator"
				}
				subjects: [_subject]
			}

			// Reads the extension-apiserver-authentication ConfigMap, which
			// lives in kube-system whatever namespace the server runs in.
			"metrics-server-auth-reader": {
				apiVersion: "rbac.authorization.k8s.io/v1"
				kind:       "RoleBinding"
				metadata: namespace: "kube-system"
				roleRef: {
					apiGroup: "rbac.authorization.k8s.io"
					kind:     "Role"
					name:     "extension-apiserver-authentication-reader"
				}
				subjects: [_subject]
			}
		}
	}
}

/////////////////////////////////////////////////////////////////
//// Guards
/////////////////////////////////////////////////////////////////

// The APIService names the Service, and the RBAC subject names the
// ServiceAccount; assert both against the rendered Deployment name so the
// three can never drift apart.
_serverResourceName: "\(#components.server.#names.resourceName)" & "metrics-server"
