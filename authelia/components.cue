// One component, `authelia`: a StatefulSet with one pod and one claim, a
// ConfigMap with the settings, a Service and an optional HTTPRoute.
//
//   before-start   the script in #config.beforeStart, when it is set
//   setup          checks the Secret and the settings, and copies each key to memory
//   authelia       the login page and OpenID Connect on 9091
//
// The claim is `data-<instance>-authelia-0`. Rename the component or the volume and
// every instance starts without a second factor.
package authelia

import (
	"encoding/json"
	"strings"
	bp "opmodel.dev/catalogs/opm/blueprints/v1beta2"
	res "opmodel.dev/catalogs/opm/resources/v1beta2"
	tr "opmodel.dev/catalogs/opm/traits/v1beta2"
)

// Re-declared on purpose: a field of the embedded m.#Module is not in lexical
// scope here, and declaring the slot makes the references below resolve to the
// value that core computes.
#ctx: instance: name: string

#components: authelia: {
	bp.#StatefulWorkload
	res.#ConfigMaps
	tr.#Expose
	tr.#SecurityContext
	tr.#WorkloadIdentity
	if #config.httpRoute != _|_ {
		tr.#HttpRoute
	}

	metadata: name: "authelia"

	_volumes: spec.statefulWorkload.volumes

	_secretName: string | *"\(#ctx.instance.name)-authelia"
	if #config.secretName != _|_ {
		_secretName: #config.secretName
	}

	_hasClients: len(#config.clients) > 0

	// The keys in the Secret, with how many characters each needs at least, and
	// the setting that Authelia reads from a file.
	_keys: {
		SESSION_SECRET: {least: 32, setting: "SESSION_SECRET"}
		STORAGE_ENCRYPTION_KEY: {least: 32, setting: "STORAGE_ENCRYPTION_KEY"}
		RESET_PASSWORD_JWT_SECRET: {least: 32, setting: "IDENTITY_VALIDATION_RESET_PASSWORD_JWT_SECRET"}
		LDAP_PASSWORD: {least: 1, setting: "AUTHENTICATION_BACKEND_LDAP_PASSWORD"}
		if _hasClients {
			OIDC_HMAC_SECRET: {least: 32, setting: "IDENTITY_PROVIDERS_OIDC_HMAC_SECRET"}
			// No setting: `setup` writes it into a configuration file of its own.
			OIDC_PRIVATE_KEY: {least: 1, setting: ""}
		}
		if #config.smtp != _|_ {
			SMTP_PASSWORD: {least: 1, setting: "NOTIFIER_SMTP_PASSWORD"}
		}
	}

	// What the module sets itself. #config.settings refuses all of it.
	_ownSettings: {
		server: {
			address: "tcp://:9091/"
			// Else Authelia writes a file beside its program, which is read-only.
			disable_healthcheck: true
		}
		storage: local: path: "/data/db.sqlite3"
		session: cookies: [{
			domain:       #config.cookieDomain
			authelia_url: "https://\(#config.hostname)"
		}]
		authentication_backend: ldap: {
			implementation: #config.ldap.implementation
			address:        #config.ldap.address
			base_dn:        #config.ldap.baseDN
			user:           #config.ldap.user
		}
		if #config.smtp != _|_ {
			notifier: smtp: {
				address:  #config.smtp.address
				sender:   #config.smtp.sender
				username: #config.smtp.username
			}
		}
		if #config.smtp == _|_ {
			notifier: filesystem: filename: "/tmp/notification.txt"
		}
		if #config.mailTexts != _|_ {
			notifier: template_path: "/etc/authelia"
		}

		// Nothing here asks Authelia about single requests. Without a rule it takes
		// only a policy that lets every account in, so there is one, for its own name.
		if #config.settings.access_control == _|_ {
			access_control: {
				default_policy: "deny"
				rules: [{domain: #config.hostname, policy: "one_factor"}]
			}
		}
		if _hasClients {
			identity_providers: oidc: {
				authorization_policies: {
					for name, c in #config.clients {
						(name): {
							default_policy: "deny"
							// One rule for each group: several in one would mean that somebody has to
							// be in all of them.
							rules: [for group in c.groups {
								policy: [if c.secondFactor {"two_factor"}, "one_factor"][0]
								subject: "group:\(group)"
							}]
						}
					}
				}
				clients: [for name, c in #config.clients {
					client_id:            name
					client_secret:        c.secretHash
					redirect_uris:        c.redirectURIs
					authorization_policy: name
					consent_mode:         "implicit"
					scopes: ["openid", "profile", "email", "groups"]
					token_endpoint_auth_method: {header: "client_secret_basic", form: "client_secret_post"}[c.secretIn]
				}]
			}
		}
	}

	// Authelia puts the files together, and the later one wins. Two files and not
	// one struct, because the refusals in #config.settings would meet what the
	// module sets.
	_env: {
		X_AUTHELIA_CONFIG: {
			name: "X_AUTHELIA_CONFIG"
			value: strings.Join(["/etc/authelia/settings.json", "/etc/authelia/module.json", if _hasClients {"/run/authelia/oidc-key.yml"}], ",")
		}
		for key, k in _keys if k.setting != "" {
			"AUTHELIA_\(k.setting)_FILE": {name: "AUTHELIA_\(k.setting)_FILE", value: "/run/authelia/\(key)"}
		}
	}

	// Authelia itself runs with an empty SESSION_SECRET, OIDC_HMAC_SECRET or
	// SMTP_PASSWORD and says nothing, and with such keys a login can be forged. So
	// `setup` checks each key. Only `setup` sees the Secret, which can change while
	// the pod runs, and Authelia reads the copies in memory. Then Authelia looks at
	// the whole configuration, which also finds a key that is no RSA key.
	_setupScript: """
		umask 077
		stop() {
		  echo "setup: $*" >&2
		  exit 1
		}
		for entry in \(strings.Join([for k, v in _keys {"\(k):\(v.least)"}], " ")); do
		  key=${entry%:*} least=${entry##*:}
		  value=$(cat "/run/authelia-secret/$key")
		  [ -n "$value" ] || stop "$key is empty in the Secret"
		  [ "${#value}" -ge "$least" ] || stop "$key in the Secret has fewer than $least characters"
		  printf '%s' "$value" >"/run/authelia/$key"
		done
		if [ -e /run/authelia/OIDC_PRIVATE_KEY ]; then
		  {
		    printf 'identity_providers:\\n  oidc:\\n    jwks:\\n      - key: |\\n'
		    sed 's/^/          /' /run/authelia/OIDC_PRIVATE_KEY
		    echo
		  } >/run/authelia/oidc-key.yml
		  rm /run/authelia/OIDC_PRIVATE_KEY
		fi
		if ! said=$(authelia config validate 2>/dev/null); then
		  echo "$said" >&2
		  case "$said" in
		    *jwks*) stop "OIDC_PRIVATE_KEY in the Secret is not a whole RSA key as PEM" ;;
		    *) stop "Authelia does not take this configuration, its own lines above say why" ;;
		  esac
		fi
		echo "setup: done"
		"""

	_mounts: {
		data: _volumes.data & {mountPath: "/data"}
		keys: _volumes.keys & {mountPath: "/run/authelia"}
		tmp: _volumes.tmp & {mountPath: "/tmp"}
	}

	_settingsMount: _volumes.settings & {mountPath: "/etc/authelia", readOnly: true}

	_beforeStart: [...]
	if #config.beforeStart == _|_ {
		_beforeStart: []
	}

	// `$` is doubled, because Kubernetes turns `$$` into `$` and `$(NAME)` into the
	// variable NAME.
	if #config.beforeStart != _|_ {
		_beforeStart: [{
			name:  "before-start"
			image: #config.image
			command: ["sh", "-ec", "cd /data\n\(strings.Replace(#config.beforeStart.script, "$", "$$", -1))"]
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
		command: ["sh", "-euc", strings.Replace(_setupScript, "$(", "$$(", -1)]
		env: _env
		volumeMounts: {
			keys:     _mounts.keys
			tmp:      _mounts.tmp
			settings: _settingsMount
			// A setting may name a file there, and Authelia looks for it.
			data: _mounts.data & {readOnly: true}
			secret: _volumes.secret & {mountPath: "/run/authelia-secret", readOnly: true}
		}
	}

	// Hoisted conditionals: a guard inside `spec` meets its closedness.
	if #config.resources != _|_ {
		_setup: resources: #config.resources
		spec: statefulWorkload: container: resources: #config.resources
	}
	if #config.httpRoute != _|_ {
		spec: httpRoute: {
			hostnames: #config.httpRoute.hostnames
			rules: [{
				matches: [{path: {type: "PathPrefix", value: "/"}}]
				backendPort: 80
			}]
		}
	}
	if #config.httpRoute != _|_ if #config.httpRoute.gatewayRef != _|_ {
		spec: httpRoute: gatewayRef: #config.httpRoute.gatewayRef
	}

	spec: {
		statefulWorkload: {
			// One copy: SQLite and the volume allow no second one, and the sign-ins lie
			// in memory.
			scaling: count: 1
			restartPolicy: "Always"
			updateStrategy: type: "RollingUpdate"

			initContainers: [for c in _beforeStart {c}, _setup]

			container: {
				name:  "authelia"
				image: #config.image
				command: ["authelia"]
				ports: http: {name: "http", targetPort: 9091}
				env:          _env
				volumeMounts: _mounts
				volumeMounts: settings: _settingsMount

				readinessProbe: {
					httpGet: {path: "/api/health", port: 9091}
					periodSeconds:    5
					timeoutSeconds:   5
					failureThreshold: 3
				}
				livenessProbe: {
					httpGet: {path: "/api/health", port: 9091}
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
				settings: {
					name:      "settings"
					configMap: spec.configMaps["settings"]
				}
				keys: {name: "keys", emptyDir: medium: "memory"}
				tmp: {name: "tmp", emptyDir: {}}
				// Files with `items`: a missing key stops the pod, and the event names it.
				secret: {
					name: "secret"
					secretRef: {
						name: _secretName
						items: [for k, _ in _keys {key: k, path: k}]
						defaultMode: 0o440
					}
				}
			}
		}

		// Immutable: other settings make another ConfigMap, and with it a new pod.
		configMaps: "settings": {
			immutable: true
			data: {
				"settings.json": json.Marshal(#config.settings)
				"module.json":   json.Marshal(_ownSettings)
				// Authelia wants the line ends of a mail in them.
				if #config.mailTexts != _|_ {
					for name, text in #config.mailTexts {
						(name): strings.Replace(strings.Replace(text, "\r\n", "\n", -1), "\n", "\r\n", -1)
					}
				}
			}
		}

		expose: {
			ports: http: {name: "http", targetPort: 9091, exposedPort: 80}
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

		// Authelia never talks to Kubernetes, so the pod gets no token.
		workloadIdentity: {name: "default", automountToken: false}
	}
}
