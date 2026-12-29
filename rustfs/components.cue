// One component, `rustfs`: a StatefulSet with one pod and one claim, and a
// Service with the ports `s3` and `console`.
//
// The claim is `data-<instance>-rustfs-0`. Rename the component and every
// instance starts with an empty disk, without an error. Kubernetes refuses a
// renamed volume, and RustFS refuses its own data at another path.
package rustfs

import (
	bp "opmodel.dev/catalogs/opm/blueprints/v1beta2"
	tr "opmodel.dev/catalogs/opm/traits/v1beta2"
)

// Re-declared on purpose: a field of the embedded m.#Module is not in lexical
// scope here, and declaring the slot makes the references below resolve to the
// value that core computes.
#ctx: instance: name: string

#components: rustfs: {
	bp.#StatefulWorkload
	tr.#Expose
	tr.#SecurityContext
	tr.#WorkloadIdentity

	metadata: name: "rustfs"

	_volumes: spec.statefulWorkload.volumes

	_adminSecretName: string | *"\(#ctx.instance.name)-rustfs-admin"
	if #config.secretNames != _|_ if #config.secretNames.admin != _|_ {
		_adminSecretName: #config.secretNames.admin
	}

	// RustFS only warns about the login from the factory. Its own script goes on
	// with `exec`, so the signals of Kubernetes reach the store.
	_startScript: """
		if grep -qxE '[[:space:]]*rustfsadmin[[:space:]]*' /run/rustfs/admin/secret-key; then
		  echo "refused: the secret-key in the Secret is the one from the factory. Put another one there." >&2
		  exit 1
		fi
		exec /etc/rustfs/entrypoint.sh rustfs
		"""

	// Hoisted conditionals: a guard inside `spec` meets its closedness.
	if #config.resources != _|_ {
		spec: statefulWorkload: container: resources: #config.resources
	}
	if #config.console.enabled {
		spec: statefulWorkload: container: ports: console: {name: "console", targetPort: 9001}
		spec: expose: ports: console: {name: "console", targetPort: 9001, exposedPort: 9001}
	}

	spec: {
		statefulWorkload: {
			// One copy: two pods on one disk destroy the data.
			scaling: count: 1
			restartPolicy: "Always"
			updateStrategy: type: "RollingUpdate"

			container: {
				name:  "rustfs"
				image: #config.image
				command: ["sh", "-c", _startScript]
				ports: s3: {name: "s3", targetPort: 9000}
				env: {
					RUSTFS_VOLUMES: {name: "RUSTFS_VOLUMES", value: "/data"}
					RUSTFS_ADDRESS: {name: "RUSTFS_ADDRESS", value: ":9000"}
					RUSTFS_CONSOLE_ADDRESS: {name: "RUSTFS_CONSOLE_ADDRESS", value: ":9001"}
					RUSTFS_CONSOLE_ENABLE: {name: "RUSTFS_CONSOLE_ENABLE", value: "\(#config.console.enabled)"}
					RUSTFS_REGION: {name: "RUSTFS_REGION", value: #config.region}
					// Files, because RustFS stops when one is missing. Without any login it
					// starts with the one from the factory.
					RUSTFS_ACCESS_KEY_FILE: {name: "RUSTFS_ACCESS_KEY_FILE", value: "/run/rustfs/admin/access-key"}
					RUSTFS_SECRET_KEY_FILE: {name: "RUSTFS_SECRET_KEY_FILE", value: "/run/rustfs/admin/secret-key"}
					// Empty: the log goes to the output of the container.
					RUSTFS_OBS_LOG_DIRECTORY: {name: "RUSTFS_OBS_LOG_DIRECTORY", value: ""}
					// RustFS asks version.rustfs.com at each start otherwise.
					RUSTFS_CHECK_UPDATE: {name: "RUSTFS_CHECK_UPDATE", value: "false"}
				}
				volumeMounts: {
					data: _volumes.data & {mountPath: "/data"}
					tmp: _volumes.tmp & {mountPath: "/tmp"}
					admin: _volumes.admin & {mountPath: "/run/rustfs/admin", readOnly: true}
				}

				readinessProbe: {
					httpGet: {path: "/health/ready", port: 9000}
					periodSeconds:    5
					timeoutSeconds:   5
					failureThreshold: 3
				}
				// The port only: a restart mends no disk.
				livenessProbe: {
					tcpSocket: port: 9000
					initialDelaySeconds: 60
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
				// With `items` a missing key stops the pod.
				admin: {
					name: "admin"
					secretRef: {
						name: _adminSecretName
						items: [
							{key: "access-key", path: "access-key"},
							{key: "secret-key", path: "secret-key"},
						]
						defaultMode: 0o440
					}
				}
			}
		}

		expose: {
			ports: s3: {name: "s3", targetPort: 9000, exposedPort: 9000}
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

		// RustFS never talks to Kubernetes, so the pod gets no token.
		workloadIdentity: {name: "default", automountToken: false}
	}
}
