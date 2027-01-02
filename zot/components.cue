// One component, `zot`: a StatefulSet with one pod and one claim, a ConfigMap
// with zot's settings, and a Service with the port `http`.
//
// The claim is `data-<instance>-zot-0`. Rename the component and every instance
// starts with an empty registry, without an error.
package zot

import (
	"encoding/json"

	bp "opmodel.dev/catalogs/opm/blueprints/v1beta2"
	res "opmodel.dev/catalogs/opm/resources/v1beta2"
	tr "opmodel.dev/catalogs/opm/traits/v1beta2"
)

// Re-declared on purpose: a field of the embedded m.#Module is not in lexical
// scope here, and declaring the slot makes the references below resolve to the
// value that core computes.
#ctx: instance: name: string

#components: zot: {
	bp.#StatefulWorkload
	res.#ConfigMaps
	tr.#Expose
	tr.#SecurityContext
	tr.#WorkloadIdentity

	metadata: name: "zot"

	_volumes: spec.statefulWorkload.volumes

	_usersSecretName: string | *"\(#ctx.instance.name)-zot-users"
	if #config.secretNames != _|_ if #config.secretNames.users != _|_ {
		_usersSecretName: #config.secretNames.users
	}

	_write: ["read", "create", "update", if #config.allowDelete {"delete"}]

	// What the users of the Secret can do. zot adds `defaultPolicy` to what a name
	// has, so with publishers it must hold no more than `read`.
	_rights: {
		if #config.publishers == _|_ {
			defaultPolicy: _write
		}
		if #config.publishers != _|_ {
			policies: [{users: #config.publishers, actions: _write}]
			defaultPolicy: ["read"]
		}
	}

	// zot's own settings. Without `anonymousPolicy` nobody gets in without a login.
	// For a repository zot takes one pattern alone, the longest that fits, so each
	// one holds the rights of the users again.
	_settings: {
		distSpecVersion: "1.1.1"
		storage: rootDirectory: "/var/lib/registry"
		http: {
			address: "0.0.0.0"
			port:    "5000"
			if #config.requestTimeout != _|_ {
				readTimeout:  #config.requestTimeout
				writeTimeout: #config.requestTimeout
			}
			auth: {
				htpasswd: path: "/run/zot/users/htpasswd"
				// Behind a gateway zot sees plain http, and would let a browser send
				// the cookie of a login over http too.
				if #config.webPage {
					secureSession: true
				}
			}
			accessControl: repositories: {
				"**": {
					_rights
					if #config.anonymousRead {
						anonymousPolicy: ["read"]
					}
				}
				if #config.anonymousRepositories != _|_ for pattern in #config.anonymousRepositories {
					(pattern): {
						_rights
						anonymousPolicy: ["read"]
					}
				}
			}
		}
		log: level: "info"
		// Without `cve` zot fetches no list of weak spots from outside.
		if #config.webPage {
			extensions: {
				search: enable: true
				ui: enable:     true
			}
		}
	}

	// Both hold only what zot finds in the images too, beside the stars and
	// counts of the web page.
	_freshDatabases: {
		name:  "fresh-databases"
		image: #config.initImage
		command: ["rm", "-f", "/var/lib/registry/cache.db", "/var/lib/registry/meta.db"]
		volumeMounts: data: _volumes.data & {mountPath: "/var/lib/registry"}
	}

	// Hoisted conditionals: a guard inside `spec` meets its closedness.
	if #config.resources != _|_ {
		_freshDatabases: resources: #config.resources
		spec: statefulWorkload: container: resources: #config.resources
	}
	if #config.freshDatabases {
		spec: statefulWorkload: initContainers: [_freshDatabases]
	}

	spec: {
		statefulWorkload: {
			// One copy: two programs on one folder destroy it.
			scaling: count: 1
			restartPolicy: "Always"
			updateStrategy: type: "RollingUpdate"

			container: {
				name:  "zot"
				image: #config.image
				args: ["serve", "/etc/zot/config.json"]
				ports: http: {name: "http", targetPort: 5000}
				volumeMounts: {
					data: _volumes.data & {mountPath: "/var/lib/registry"}
					tmp: _volumes.tmp & {mountPath: "/tmp"}
					settings: _volumes.settings & {mountPath: "/etc/zot", readOnly: true}
					// The folder and not the file: then a changed Secret reaches the pod.
					users: _volumes.users & {mountPath: "/run/zot/users", readOnly: true}
				}

				readinessProbe: {
					httpGet: {path: "/readyz", port: 5000}
					periodSeconds:    5
					timeoutSeconds:   5
					failureThreshold: 3
				}
				livenessProbe: {
					httpGet: {path: "/livez", port: 5000}
					initialDelaySeconds: 30
					periodSeconds:       20
					timeoutSeconds:      5
					failureThreshold:    6
				}
			}

			volumes: {
				data: {
					name: "data"
					persistentClaim: {
						size:         #config.storage.data.size
						accessMode:   "ReadWriteOnce"
						storageClass: #config.storage.data.storageClass
					}
				}
				tmp: {name: "tmp", emptyDir: {}}
				settings: {
					name:      "settings"
					configMap: spec.configMaps["settings"]
				}
				// With `items` a missing key stops the pod.
				users: {
					name: "users"
					secretRef: {
						name: _usersSecretName
						items: [{key: "htpasswd", path: "htpasswd"}]
						defaultMode: 0o440
					}
				}
			}
		}

		// Immutable: other settings make another ConfigMap, and with it a new pod.
		configMaps: "settings": {
			immutable: true
			data: "config.json": json.Marshal(_settings)
		}

		expose: {
			ports: http: {name: "http", targetPort: 5000, exposedPort: 5000}
			type: "ClusterIP"
		}

		// What the Pod Security level `restricted` asks for, and a read-only root.
		securityContext: {
			runAsNonRoot:             true
			runAsUser:                10001
			runAsGroup:               10001
			fsGroup:                  10001
			readOnlyRootFilesystem:   true
			allowPrivilegeEscalation: false
			capabilities: drop: ["ALL"]
			seccompProfile: type: "RuntimeDefault"
		}

		// zot never talks to Kubernetes, so the pod gets no token.
		workloadIdentity: {name: "default", automountToken: false}
	}
}
