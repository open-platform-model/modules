// One component, `lldap`: a StatefulSet with one pod and one claim, a Service
// and an optional HTTPRoute.
//
//   before-start   the script in #config.beforeStart, when it is set
//   setup          checks the Secret, makes groups and accounts for programs
//   lldap          LDAP on 3890, the page with the accounts on 17170
//
// The claim is `data-<instance>-lldap-0`. Rename the component or the volume and
// every instance starts without an account.
package lldap

import (
	"encoding/json"
	"strings"
	bp "opmodel.dev/catalogs/opm/blueprints/v1beta2"
	tr "opmodel.dev/catalogs/opm/traits/v1beta2"
)

// Re-declared on purpose: a field of the embedded m.#Module is not in lexical
// scope here, and declaring the slot makes the references below resolve to the
// value that core computes.
#ctx: instance: name: string

#components: lldap: {
	bp.#StatefulWorkload
	tr.#Expose
	tr.#SecurityContext
	tr.#WorkloadIdentity
	if #config.httpRoute != _|_ {
		tr.#HttpRoute
	}

	metadata: name: "lldap"

	_volumes: spec.statefulWorkload.volumes

	_secretName: string | *"\(#ctx.instance.name)-lldap"
	if #config.secretName != _|_ {
		_secretName: #config.secretName
	}

	// The keys in the Secret, and how many characters each needs at least.
	_keys: {
		JWT_SECRET:     32
		KEY_SEED:       32
		ADMIN_PASSWORD: 8
		for name, _ in #config.programs {"PROGRAM_\(name)": 8}
	}

	_env: {
		LLDAP_LDAP_BASE_DN: {name: "LLDAP_LDAP_BASE_DN", value: strings.Replace(#config.baseDN, "$", "$$", -1)}
		LLDAP_HTTP_URL: {name: "LLDAP_HTTP_URL", value: "https://\(#config.hostname)"}
		LLDAP_DATABASE_URL: {name: "LLDAP_DATABASE_URL", value: "sqlite:///data/users.db?mode=rwc"}
		LLDAP_JWT_SECRET_FILE: {name: "LLDAP_JWT_SECRET_FILE", value: "/run/lldap/JWT_SECRET"}
		LLDAP_KEY_SEED_FILE: {name: "LLDAP_KEY_SEED_FILE", value: "/run/lldap/KEY_SEED"}
		LLDAP_LDAP_USER_PASS_FILE: {name: "LLDAP_LDAP_USER_PASS_FILE", value: "/run/lldap/ADMIN_PASSWORD"}
		// So the Secret always opens the page, also after a restore.
		LLDAP_FORCE_LDAP_USER_PASS_RESET: {name: "LLDAP_FORCE_LDAP_USER_PASS_RESET", value: "always"}
	}

	_mounts: {
		data: _volumes.data & {mountPath: "/data"}
		keys: _volumes.keys & {mountPath: "/run/lldap"}
		tmp: _volumes.tmp & {mountPath: "/tmp"}
	}

	// LLDAP itself runs with an empty JWT_SECRET, with which anybody can sign a
	// login for the administrator, and says nothing. So `setup` checks each key.
	// Only `setup` sees the Secret, which can change while the pod runs, and
	// LLDAP reads the copies in memory.
	//
	// Groups and accounts are made through the API of an LLDAP that listens inside
	// the pod only. It has changed the database before the server starts, so no
	// probe stops that halfway. The display name marks an account that `setup` made,
	// so that it never takes over the one of a person.
	_setupScript: """
		umask 077
		stop() {
		  echo "setup: $*" >&2
		  exit 1
		}
		for entry in \(strings.Join([for k, n in _keys {"\(k):\(n)"}], " ")); do
		  key=${entry%:*} least=${entry##*:}
		  value=$(cat "/run/lldap-secret/$key")
		  [ -n "$value" ] || stop "$key is empty in the Secret"
		  [ "${#value}" -ge "$least" ] || stop "$key in the Secret has fewer than $least characters"
		  printf '%s' "$value" >"/run/lldap/$key"
		done

		url=http://127.0.0.1:17170
		LLDAP_HTTP_HOST=127.0.0.1 LLDAP_LDAP_HOST=127.0.0.1 /app/lldap run &
		server=$!
		until curl -fs -o /dev/null "$url/health"; do
		  kill -0 "$server" 2>/dev/null || stop "LLDAP stopped, its own lines above say why"
		  sleep 0.2
		done
		token=$(jq -n --rawfile p /run/lldap/ADMIN_PASSWORD '{username: "admin", password: $p}' |
		  curl -fsS -H 'content-type: application/json' --data-binary @- "$url/auth/simple/login" | jq -er .token) ||
		  stop "the account admin does not open with ADMIN_PASSWORD"
		# ask QUERY VARIABLES: gives the answer, and stops at an error
		ask() {
		  answer=$(jq -n --arg q "$1" --argjson v "$2" '{query: $q, variables: $v}' |
		    curl -fsS -H 'content-type: application/json' -H "authorization: Bearer $token" --data-binary @- "$url/api/graphql") || stop "LLDAP does not answer"
		  if printf '%s' "$answer" | jq -e '.errors // empty | length > 0' >/dev/null; then
		    stop "$(printf '%s' "$answer" | jq -r '[.errors[].message] | join("; ")')"
		  fi
		  printf '%s' "$answer"
		}
		groups='{groups {id displayName users {id}}}'

		there=$(ask "$groups" '{}')
		printf '%s' "$GROUPS_WANTED" | jq -c --argjson t "$there" '[$t.data.groups[].displayName | ascii_downcase] as $have | .[] | select(ascii_downcase | IN($have[]) | not)' | while read -r name; do
		  ask 'mutation($n: String!) {createGroup(name: $n) {id}}' "{\\"n\\": $name}" >/dev/null
		  echo "setup: made the group $name"
		done

		there=$(ask "$groups" '{}')
		people=$(ask '{users {id displayName}}' '{}')
		printf '%s' "$PROGRAMS_WANTED" | jq -r 'to_entries[] | "\\(.key) \\(.value.role)"' | while read -r name role; do
		  case "$role" in
		    read) group=lldap_strict_readonly other=lldap_password_manager ;;
		    *) group=lldap_password_manager other=lldap_strict_readonly ;;
		  esac
		  mark="Program $name"
		  found=$(printf '%s' "$people" | jq -r --arg n "$name" '.data.users[] | select(.id == $n) | "x" + .displayName')
		  if [ -z "$found" ]; then
		    ask 'mutation($u: CreateUserInput!) {createUser(user: $u) {id}}' "$(jq -n --arg n "$name" --arg d "$mark" '{u: {id: $n, displayName: $d, email: ($n + "@program.invalid")}}')" >/dev/null
		    echo "setup: made the account $name"
		  elif [ "$found" != "x$mark" ]; then
		    stop "the account $name is there already and was not made for a program. Take another name in programs"
		  fi
		  LLDAP_USER_PASSWORD=$(cat "/run/lldap/PROGRAM_$name") /app/lldap_set_password --base-url "$url" --token "$token" --username "$name" --bypass-password-policy >/dev/null ||
		    stop "the password of the account $name was not set"
		  id_of() { printf '%s' "$there" | jq --arg g "$1" '.data.groups[] | select(.displayName == $g) | .id'; }
		  has() { printf '%s' "$there" | jq -e --arg g "$1" --arg n "$name" '.data.groups[] | select(.displayName == $g) | .users | any(.id == $n)' >/dev/null; }
		  if ! has "$group"; then
		    ask 'mutation($u: String!, $g: Int!) {addUserToGroup(userId: $u, groupId: $g) {ok}}' "$(jq -n --arg u "$name" --argjson g "$(id_of "$group")" '{u: $u, g: $g}')" >/dev/null
		  fi
		  if has "$other"; then
		    ask 'mutation($u: String!, $g: Int!) {removeUserFromGroup(userId: $u, groupId: $g) {ok}}' "$(jq -n --arg u "$name" --argjson g "$(id_of "$other")" '{u: $u, g: $g}')" >/dev/null
		  fi
		done
		rm -f /run/lldap/PROGRAM_*

		kill "$server"
		wait "$server" || true
		echo "setup: done"
		"""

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
		command: ["bash", "-euo", "pipefail", "-c", strings.Replace(_setupScript, "$(", "$$(", -1)]
		env: {
			_env
			GROUPS_WANTED: {name: "GROUPS_WANTED", value: strings.Replace(json.Marshal(#config.groups), "$", "$$", -1)}
			PROGRAMS_WANTED: {name: "PROGRAMS_WANTED", value: json.Marshal(#config.programs)}
		}
		volumeMounts: _mounts
		volumeMounts: secret: _volumes.secret & {mountPath: "/run/lldap-secret", readOnly: true}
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
			// One copy: SQLite and the volume allow no second one.
			scaling: count: 1
			restartPolicy: "Always"
			updateStrategy: type: "RollingUpdate"

			initContainers: [for c in _beforeStart {c}, _setup]

			container: {
				name:  "lldap"
				image: #config.image
				// Without the start script of the image, which needs root.
				command: ["/app/lldap", "run"]
				ports: {
					http: {name: "http", targetPort: 17170}
					ldap: {name: "ldap", targetPort: 3890}
				}
				env:          _env
				volumeMounts: _mounts

				readinessProbe: {
					httpGet: {path: "/health", port: 17170}
					periodSeconds:    5
					timeoutSeconds:   5
					failureThreshold: 3
				}
				livenessProbe: {
					tcpSocket: port: 3890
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

		expose: {
			ports: {
				http: {name: "http", targetPort: 17170, exposedPort: 80}
				ldap: {name: "ldap", targetPort: 3890, exposedPort: 3890}
			}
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

		// LLDAP never talks to Kubernetes, so the pod gets no token.
		workloadIdentity: {name: "default", automountToken: false}
	}
}
