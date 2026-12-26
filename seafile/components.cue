// Components for the Seafile module.
//
//   seafile   — Seahub web UI and fileserver (StatefulSet) on :80, /shared volume.
//               An init container blocks startup until MariaDB accepts
//               connections; a second one patches seahub_settings.py.
//   mariadb   — MariaDB (StatefulSet), /var/lib/mysql volume.
//   memcached — Memcached (Deployment), memory only.
//
// Workload and Service names are `<instance>-<component>`, the names the
// legacy module rendered. A claim is `<volume>-<instance>-<component>-0`.
// Rename a component or a volume and the claim changes name with it.
//
// No Secret is rendered. The two containers read their passwords by `envFrom`
// from Secrets that already exist: `<instance>-seafile-env` and
// `<instance>-mariadb-env`, or the names in `#config.secretNames`.
package seafile

import (
	bp "opmodel.dev/catalogs/opm/blueprints/v1beta2"
	tr "opmodel.dev/catalogs/opm/traits/v1beta2"
)

// Re-declared on purpose: a field of the embedded m.#Module is not in lexical
// scope here, and declaring the slot makes the references below resolve to
// the value core computes. The instance name builds the Service hostnames and
// the default Secret names.
#ctx: instance: name: string

#components: {

	/////////////////////////////////////////////////////////////////
	//// Seafile — Seahub web UI and fileserver
	////
	//// Plain HTTP on :80; TLS ends at the gateway in front. The two
	//// passwords reach the container from an existing Secret whose keys are
	//// the environment variable names (envFrom).
	/////////////////////////////////////////////////////////////////

	seafile: {
		bp.#StatefulWorkload
		tr.#Expose

		// Conditional ingress
		if #config.httpRoute != _|_ {
			tr.#HttpRoute
		}

		metadata: name: "seafile"

		_volumes: spec.statefulWorkload.volumes

		// Slot `seafileEnv`: a Secret that exists before the apply (keys
		// DB_ROOT_PASSWD and SEAFILE_ADMIN_PASSWORD); referenced, never rendered.
		_envSecretName: string | *"\(#ctx.instance.name)-seafile-env"
		if #config.secretNames != _|_ if #config.secretNames.seafileEnv != _|_ {
			_envSecretName: #config.secretNames.seafileEnv
		}

		// Where the Seafile image keeps its libraries and generated config.
		_dataDir: "/shared"

		// Override block appended to the generated seahub_settings.py so Seafile
		// works behind a TLS-terminating gateway. The image's bootstrap script
		// writes the settings file only on first boot and serves plain http with
		// the wrong cache host, so an init container injects the block
		// idempotently. Python applies the last assignment, so these win over
		// the generated values.
		//   - https SERVICE_URL and FILE_SERVER_ROOT (downloads behind the proxy)
		//   - CSRF_TRUSTED_ORIGINS and SECURE_PROXY_SSL_HEADER (Django 4.2 CSRF 403)
		//   - CACHES pointed at the real <instance>-memcached Service (the image
		//     hardcodes "memcached:11211", which does not resolve here)
		_seahubSettings:     "\(_dataDir)/seafile/conf/seahub_settings.py"
		_seahubConfigScript: """
			set -e
			f=\(_seahubSettings)
			if [ ! -f "$f" ]; then
			  echo "seahub-config: settings file absent (fresh boot); overrides apply on next restart"
			  exit 0
			fi
			if grep -q OPM-MANAGED-OVERRIDES "$f"; then
			  echo "seahub-config: overrides already present"
			  exit 0
			fi
			{
			  printf '%s\\n' ''
			  printf '%s\\n' '# OPM-MANAGED-OVERRIDES'
			  printf '%s\\n' 'SERVICE_URL = "https://\(#config.seafileServerHostname)"'
			  printf '%s\\n' 'FILE_SERVER_ROOT = "https://\(#config.seafileServerHostname)/seafhttp"'
			  printf '%s\\n' 'CSRF_TRUSTED_ORIGINS = ["https://\(#config.seafileServerHostname)"]'
			  printf '%s\\n' 'SECURE_PROXY_SSL_HEADER = ("HTTP_X_FORWARDED_PROTO", "https")'
			  printf '%s\\n' 'CACHES = {"default": {"BACKEND": "django_pylibmc.memcached.PyLibMCCache", "LOCATION": "\(#ctx.instance.name)-memcached:11211"}, "locmem": {"BACKEND": "django.core.cache.backends.locmem.LocMemCache"}}'
			  printf '%s\\n' 'COMPRESS_CACHE_BACKEND = "locmem"'
			} >> "$f"
			echo "seahub-config: appended OPM overrides"
			"""

		// Hoisted conditionals (catalog CLAUDE.md closedness pitfall).
		if #config.resources != _|_ {
			spec: statefulWorkload: container: resources: #config.resources
		}
		if #config.httpRoute != _|_ {
			spec: httpRoute: {
				hostnames: #config.httpRoute.hostnames
				rules: [{
					matches: [{
						path: {
							type:  "PathPrefix"
							value: "/"
						}
					}]
					backendPort: 80
				}]
			}
		}
		if #config.httpRoute != _|_ if #config.httpRoute.gatewayRef != _|_ {
			spec: httpRoute: gatewayRef: #config.httpRoute.gatewayRef
		}

		spec: {
			statefulWorkload: {
				// One replica: /shared is ReadWriteOnce and Seafile keeps state on it.
				scaling: count: 1
				restartPolicy: "Always"
				updateStrategy: type: #config.updateStrategy

				// 1) Block startup until MariaDB accepts TCP connections (the first
				//    boot creates the databases and fails fast otherwise).
				// 2) Inject the seahub_settings.py overrides once the file exists,
				//    before the server starts.
				initContainers: [
					{
						name:  "wait-for-mariadb"
						image: #config.initImage
						command: [
							"/bin/sh", "-c",
							"until nc -z \(#ctx.instance.name)-mariadb 3306; do echo 'waiting for mariadb...'; sleep 2; done",
						]
					},
					{
						name:  "seahub-config"
						image: #config.initImage
						command: ["/bin/sh", "-c", _seahubConfigScript]
						volumeMounts: data: _volumes.data & {
							mountPath: _dataDir
						}
					},
				]

				container: {
					name:  "seafile"
					image: #config.image

					ports: http: {
						name:       "http"
						targetPort: 80
					}

					// DB_ROOT_PASSWD and SEAFILE_ADMIN_PASSWORD arrive from the
					// existing Secret named above.
					envFrom: [{secretRef: name: _envSecretName}]

					env: {
						DB_HOST: {
							name:  "DB_HOST"
							value: "\(#ctx.instance.name)-mariadb"
						}
						TIME_ZONE: {
							name:  "TIME_ZONE"
							value: #config.timezone
						}
						SEAFILE_ADMIN_EMAIL: {
							name:  "SEAFILE_ADMIN_EMAIL"
							value: #config.adminEmail
						}
						SEAFILE_SERVER_HOSTNAME: {
							name:  "SEAFILE_SERVER_HOSTNAME"
							value: #config.seafileServerHostname
						}
						// TLS ends upstream (the gateway). Do not let the image
						// attempt its own Let's Encrypt provisioning.
						SEAFILE_SERVER_LETSENCRYPT: {
							name:  "SEAFILE_SERVER_LETSENCRYPT"
							value: "false"
						}
						// Make first-boot config use https URLs even with Let's
						// Encrypt off. The image's bootstrap script honours this flag.
						FORCE_HTTPS_IN_CONF: {
							name:  "FORCE_HTTPS_IN_CONF"
							value: "true"
						}
					}

					// First boot (database schema creation) is slow: allow about ten
					// minutes before readiness fails and five before liveness starts.
					readinessProbe: {
						httpGet: {
							path: "/"
							port: 80
						}
						initialDelaySeconds: 60
						periodSeconds:       15
						timeoutSeconds:      5
						failureThreshold:    40
					}
					livenessProbe: {
						httpGet: {
							path: "/"
							port: 80
						}
						initialDelaySeconds: 300
						periodSeconds:       30
						timeoutSeconds:      5
						failureThreshold:    6
					}

					volumeMounts: data: _volumes.data & {
						mountPath: _dataDir
					}
				}

				// /shared — Seafile libraries, file blocks and generated config.
				volumes: data: {
					name:     "data"
					readOnly: false
					persistentClaim: {
						size:         #config.storage.data.size
						accessMode:   "ReadWriteOnce"
						storageClass: #config.storage.data.storageClass
					}
				}
			}

			// The web UI Service.
			expose: {
				ports: http: statefulWorkload.container.ports.http & {
					exposedPort: 80
				}
				type: #config.serviceType
			}
		}
	}

	/////////////////////////////////////////////////////////////////
	//// MariaDB — relational store for Seafile
	////
	//// Seafile creates ccnet_db, seafile_db and seahub_db on first boot
	//// through the root account. MariaDB reads the root password from an
	//// existing Secret.
	/////////////////////////////////////////////////////////////////

	mariadb: {
		bp.#StatefulWorkload
		tr.#Expose

		metadata: name: "mariadb"

		_volumes: spec.statefulWorkload.volumes

		// Slot `mariadbEnv`: a Secret that exists before the apply (key
		// MARIADB_ROOT_PASSWORD); referenced, never rendered.
		_envSecretName: string | *"\(#ctx.instance.name)-mariadb-env"
		if #config.secretNames != _|_ if #config.secretNames.mariadbEnv != _|_ {
			_envSecretName: #config.secretNames.mariadbEnv
		}

		if #config.mariadbResources != _|_ {
			spec: statefulWorkload: container: resources: #config.mariadbResources
		}

		spec: {
			statefulWorkload: {
				// One replica: /var/lib/mysql is ReadWriteOnce.
				scaling: count: 1
				restartPolicy: "Always"
				updateStrategy: type: #config.updateStrategy

				container: {
					name:  "mariadb"
					image: #config.mariadbImage

					ports: db: {
						name:       "db"
						targetPort: 3306
					}

					// MARIADB_ROOT_PASSWORD arrives from the existing Secret named above.
					envFrom: [{secretRef: name: _envSecretName}]

					env: {
						// Run mariadb-upgrade after an image version bump.
						MARIADB_AUTO_UPGRADE: {
							name:  "MARIADB_AUTO_UPGRADE"
							value: "true"
						}
					}

					readinessProbe: {
						tcpSocket: port: 3306
						initialDelaySeconds: 10
						periodSeconds:       10
						timeoutSeconds:      3
						failureThreshold:    6
					}
					livenessProbe: {
						tcpSocket: port: 3306
						initialDelaySeconds: 30
						periodSeconds:       20
						timeoutSeconds:      3
						failureThreshold:    6
					}

					volumeMounts: db: _volumes.db & {
						mountPath: "/var/lib/mysql"
					}
				}

				volumes: db: {
					name:     "db"
					readOnly: false
					persistentClaim: {
						size:         #config.storage.database.size
						accessMode:   "ReadWriteOnce"
						storageClass: #config.storage.database.storageClass
					}
				}
			}

			expose: {
				ports: db: statefulWorkload.container.ports.db & {
					exposedPort: 3306
				}
				type: "ClusterIP"
			}
		}
	}

	/////////////////////////////////////////////////////////////////
	//// Memcached — Seahub session and metadata cache
	/////////////////////////////////////////////////////////////////

	memcached: {
		bp.#StatelessWorkload
		tr.#Expose

		metadata: name: "memcached"

		spec: {
			statelessWorkload: {
				scaling: count: 1
				restartPolicy: "Always"
				// The cache holds no state and mounts no volume, so a roll may start
				// the new pod before the old one stops.
				updateStrategy: type: "RollingUpdate"

				container: {
					name:  "memcached"
					image: #config.memcachedImage
					args: ["-m", "\(#config.cacheMemoryLimit)"]

					ports: cache: {
						name:       "cache"
						targetPort: 11211
					}

					readinessProbe: {
						tcpSocket: port: 11211
						initialDelaySeconds: 5
						periodSeconds:       10
						timeoutSeconds:      3
						failureThreshold:    3
					}
				}
			}

			expose: {
				ports: cache: statelessWorkload.container.ports.cache & {
					exposedPort: 11211
				}
				type: "ClusterIP"
			}
		}
	}
}
