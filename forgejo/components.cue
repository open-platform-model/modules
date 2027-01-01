// One component, `forgejo`: a StatefulSet with one pod and one claim, a Service
// and an optional HTTPRoute.
//
//   before-start   the script in #config.beforeStart, when it is set
//   setup          link to the config file, change of the database, first account
//   forgejo        web on 3000, SSH on 2222 when #config.ssh is set
//
// The claim is `data-<instance>-forgejo-0`. Rename the component or the volume
// and every instance starts with an empty disk.
package forgejo

import (
	"encoding/hex"
	"strings"
	bp "opmodel.dev/catalogs/opm/blueprints/v1beta2"
	tr "opmodel.dev/catalogs/opm/traits/v1beta2"
)

// Re-declared on purpose: a field of the embedded m.#Module is not in lexical
// scope here, and declaring the slot makes the references below resolve to the
// value that core computes.
#ctx: instance: name: string

#components: forgejo: {
	bp.#StatefulWorkload
	tr.#Expose
	tr.#SecurityContext
	tr.#GracefulShutdown
	tr.#WorkloadIdentity
	if #config.httpRoute != _|_ {
		tr.#HttpRoute
	}

	metadata: name: "forgejo"

	_volumes: spec.statefulWorkload.volumes

	_secretName: string | *"\(#ctx.instance.name)-forgejo"
	if #config.secretName != _|_ {
		_secretName: #config.secretName
	}

	// Forgejo's own keys in the Secret, and the section that each belongs to.
	_keys: {
		SECRET_KEY:     "security"
		INTERNAL_TOKEN: "security"
		JWT_SECRET:     "oauth2"
		LFS_JWT_SECRET: "server"
	}

	// What the module sets itself. #config.settings refuses all but SSH_PORT.
	_ownSettings: {
		database: {DB_TYPE: "sqlite3", PATH: "/var/lib/gitea/data/gitea.db"}
		security: INSTALL_LOCK: true
		server: HTTP_PORT:      3000
		if #config.ssh == _|_ {
			server: {DISABLE_SSH: true, START_SSH_SERVER: false}
		}
		if #config.ssh != _|_ {
			server: {DISABLE_SSH: false, START_SSH_SERVER: true, SSH_LISTEN_PORT: 2222, SSH_SERVER_HOST_KEYS: "/etc/forgejo/SSH_HOST_KEY"}
		}
	}
	// The port in the clone address. Not a default in #config: a default there
	// that depends on `ssh` reaches the render without a value.
	if #config.ssh != _|_ if #config.settings.server.SSH_PORT == _|_ {
		_ownSettings: server: SSH_PORT: #config.ssh.port
	}

	// The image copies FORGEJO__<section>__<KEY> into the config file at each
	// start, and with __FILE at the end it reads the value from that file, here
	// from the copies that `setup` makes. In a
	// name it reads _0X<hex>_ as the character with that number, which is how `.`
	// and `-` get into a section. `$` is doubled, here and in the other texts of
	// the End-user, because Kubernetes turns `$$` into `$` and `$(NAME)` into the
	// variable NAME.
	_env: {
		for part in [#config.settings, _ownSettings] for section, keys in part for key, v in keys {
			let S = strings.Join([for c in strings.Split(section, "") {[if c =~ "^[A-Za-z0-9_]$" {c}, "_0X\(strings.ToUpper(hex.Encode(c)))_"][0]}], "")
			let K = strings.Join([for c in strings.Split(key, "") {[if c =~ "^[A-Za-z0-9_]$" {c}, "_0X\(strings.ToUpper(hex.Encode(c)))_"][0]}], "")
			"FORGEJO__\(S)__\(K)": {name: "FORGEJO__\(S)__\(K)", value: strings.Replace("\(v)", "$", "$$", -1)}
		}
		for key, section in _keys {
			"FORGEJO__\(section)__\(key)__FILE": {name: "FORGEJO__\(section)__\(key)__FILE", value: "/etc/forgejo/\(key)"}
		}
	}

	_mounts: {
		data: _volumes.data & {mountPath: "/var/lib/gitea"}
		config: _volumes.config & {mountPath: "/etc/forgejo"}
		tmp: _volumes.tmp & {mountPath: "/tmp"}
	}

	// The link comes first: the start script of the image writes the config file,
	// with the keys, to the path behind it. `forgejo migrate` runs here and not in
	// the server, so no probe stops it halfway. The list of accounts begins with
	// a header, so a last line that begins with ID means that there is none.
	//
	// Forgejo itself runs with an empty SECRET_KEY, and makes an account with an
	// empty password. In place of any other key that it cannot use, it makes one of
	// its own at each start, and says nothing. So `setup` checks each key, and only
	// `setup` sees the Secret, which can change while the pod runs. Forgejo reads
	// the copies in memory, and the SSH key there in the form of OpenSSH, because
	// ssh-keygen reads more forms than Forgejo.
	_setupScript: """
		cd /var/lib/gitea
		ini=custom/conf/app.ini
		mkdir -p custom/conf
		if [ -e "$ini" ] && [ ! -L "$ini" ]; then
		  echo "setup: $PWD/$ini is a real file from another installation, and may hold the only copy of its keys. Put them into the Secret and move the file away. See DEPLOYMENT_NOTES.md of the module." >&2
		  exit 1
		fi
		for key in \(strings.Join([for k, _ in _keys {k}], " ")); do
		  value=$(cat "/run/forgejo/keys/$key")
		  if [ -z "$value" ]; then
		    echo "setup: $key is empty in the Secret" >&2
		    exit 1
		  fi
		  usable=yes
		  case "$key" in
		    *JWT_SECRET)
		      [ "${#value}" -eq 43 ] || usable=no
		      case "$value" in *[!A-Za-z0-9_-]*) usable=no ;; esac
		      ;;
		  esac
		  if [ "$usable" = no ]; then
		    echo "setup: $key in the Secret is not one that Forgejo takes. This makes one: forgejo generate secret $key" >&2
		    exit 1
		  fi
		  (umask 077 && printf '%s' "$value" >"/etc/forgejo/$key")
		done
		if [ -e /run/forgejo/keys/SSH_HOST_KEY ]; then
		  hostkey=/etc/forgejo/SSH_HOST_KEY
		  (umask 077 && printf '%s\\n' "$(cat /run/forgejo/keys/SSH_HOST_KEY)" >"$hostkey")
		  if ! ssh-keygen -q -p -P "" -N "" -f "$hostkey" >/dev/null; then
		    echo "setup: SSH_HOST_KEY in the Secret is not a private key, or it has a passphrase" >&2
		    exit 1
		  fi
		  echo "setup: the SSH key of this forge is $(ssh-keygen -y -f "$hostkey")"
		  echo "setup: the fingerprint of the SSH key is $(ssh-keygen -l -f "$hostkey")"
		fi
		ln -sfn /etc/forgejo/app.ini "$ini"
		/usr/local/bin/docker-entrypoint.sh forgejo migrate
		echo "setup: the database is ready"
		if [ -n "${ADMIN_USERNAME:-}" ]; then
		  accounts=$(forgejo admin user list)
		  case "$(printf '%s\\n' "$accounts" | tail -n 1)" in
		    "ID "*)
		      password=$(cat /run/forgejo/admin/ADMIN_PASSWORD)
		      if [ "${#password}" -lt 8 ]; then
		        echo "setup: ADMIN_PASSWORD in the Secret has fewer than 8 characters" >&2
		        exit 1
		      fi
		      forgejo admin user create --admin --must-change-password=true --username "$ADMIN_USERNAME" --email "$ADMIN_EMAIL" --password "$password"
		      ;;
		    *) echo "setup: there is an account already, so none is made" ;;
		  esac
		fi
		"""

	_beforeStart: [...]
	if #config.beforeStart == _|_ {
		_beforeStart: []
	}
	if #config.beforeStart != _|_ {
		_beforeStart: [{
			name:  "before-start"
			image: #config.image
			command: ["sh", "-ec", "cd /var/lib/gitea\n\(strings.Replace(#config.beforeStart.script, "$", "$$", -1))"]
			volumeMounts: {
				data: _mounts.data
				tmp:  _mounts.tmp
			}
			if #config.resources != _|_ {
				resources: #config.resources
			}
		}]
	}

	_setup: {
		name:  "setup"
		image: #config.image
		command: ["sh", "-ec", _setupScript]
		env:          _env
		volumeMounts: _mounts
		volumeMounts: keys: _volumes.keys & {mountPath: "/run/forgejo/keys", readOnly: true}
	}

	// The password of the first account is a volume of its own, and only `setup`
	// mounts it.
	if #config.admin != _|_ {
		_setup: {
			env: {
				ADMIN_USERNAME: {name: "ADMIN_USERNAME", value: strings.Replace(#config.admin.username, "$", "$$", -1)}
				ADMIN_EMAIL: {name: "ADMIN_EMAIL", value: strings.Replace(#config.admin.email, "$", "$$", -1)}
			}
			volumeMounts: admin: _volumes.admin & {mountPath: "/run/forgejo/admin", readOnly: true}
		}
		spec: statefulWorkload: volumes: admin: {
			name: "admin"
			secretRef: {
				name: _secretName
				items: [{key: "ADMIN_PASSWORD", path: "ADMIN_PASSWORD"}]
				defaultMode: 0o440
			}
		}
	}

	// Hoisted conditionals: a guard inside `spec` meets its closedness.
	if #config.resources != _|_ {
		_setup: resources: #config.resources
		spec: statefulWorkload: container: resources: #config.resources
	}
	if #config.ssh != _|_ {
		spec: statefulWorkload: container: ports: ssh: {name: "ssh", targetPort: 2222}
		spec: expose: ports: ssh: {name: "ssh", targetPort: 2222, exposedPort: #config.ssh.port}
	}
	if #config.httpRoute != _|_ {
		spec: httpRoute: {
			hostnames: #config.httpRoute.hostnames
			rules: [{
				matches: [{path: {type: "PathPrefix", value: "/"}}]
				backendPort: 80
				// No time limit. A gateway may have one of its own, Envoy Gateway 15
				// seconds, and a clone or a push that takes longer breaks off.
				timeouts: request: "0s"
			}]
		}
	}
	if #config.httpRoute != _|_ if #config.httpRoute.gatewayRef != _|_ {
		spec: httpRoute: gatewayRef: #config.httpRoute.gatewayRef
	}

	spec: {
		statefulWorkload: {
			// One copy: SQLite and the volume allow no second one.
			scaling: count: 1
			restartPolicy: "Always"
			updateStrategy: type: "RollingUpdate"

			initContainers: [for c in _beforeStart {c}, _setup]

			container: {
				name:  "forgejo"
				image: #config.image
				ports: http: {name: "http", targetPort: 3000}
				env:          _env
				volumeMounts: _mounts

				// /api/healthz fails with the database or the cache too. A restart mends
				// neither, so the liveness probe looks at the port only.
				readinessProbe: {
					httpGet: {path: "/api/healthz", port: 3000}
					periodSeconds:    5
					timeoutSeconds:   5
					failureThreshold: 3
				}
				livenessProbe: {
					tcpSocket: port: 3000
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
				// In memory, because the config file and the copies hold the keys.
				config: {name: "config", emptyDir: medium: "memory"}
				tmp: {name: "tmp", emptyDir: {}}
				// Files with `items`: a missing key stops the pod. With envFrom Forgejo
				// would start with an empty SECRET_KEY and report nothing.
				keys: {
					name: "keys"
					secretRef: {
						name: _secretName
						items: [
							for k, _ in _keys {key: k, path: k},
							if #config.ssh != _|_ {key: "SSH_HOST_KEY", path: "SSH_HOST_KEY"},
						]
						defaultMode: 0o440
					}
				}
			}
		}

		expose: {
			ports: http: {name: "http", targetPort: 3000, exposedPort: 80}
			type: "ClusterIP"
		}

		// What the Pod Security level `restricted` asks for, and a read-only root.
		securityContext: {
			runAsNonRoot:             true
			runAsUser:                1000
			runAsGroup:               1000
			fsGroup:                  1000
			readOnlyRootFilesystem:   true
			allowPrivilegeEscalation: false
			capabilities: drop: ["ALL"]
			seccompProfile: type: "RuntimeDefault"
		}

		// Forgejo never talks to Kubernetes, so the pod gets no token.
		workloadIdentity: {name: "default", automountToken: false}

		// Forgejo gives running requests up to 60 seconds to end.
		gracefulShutdown: terminationGracePeriodSeconds: 75
	}
}
