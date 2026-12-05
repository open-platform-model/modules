// Package seafile defines the Seafile Community Edition module.
// Self-hosted file sync and share: the Seafile server (Seahub web UI and
// fileserver) backed by a MariaDB database and a Memcached cache:
// - module.cue:     metadata and config schema
// - components.cue: component definitions (catalog blueprints and traits)
//
// Three components, named so the rendered object names stay the ones the
// legacy module produced (`<instance>-<component>`):
//   seafile   — StatefulSet, Service, optional HTTPRoute, /shared volume
//   mariadb   — StatefulSet, Service, /var/lib/mysql volume
//   memcached — Deployment and Service, no storage
//
// Cross-component DNS: the Seafile server reaches MariaDB at
// `<instance>-mariadb` and Memcached at `<instance>-memcached`. Both names
// derive from the instance name, so nothing in `#config` repeats it.
//
// Upstream: https://github.com/haiwen/seafile-docker
package seafile

import (
	id "opmodel.dev/modules/seafile/identity"
	m "opmodel.dev/core@v2"
	res "opmodel.dev/catalogs/opm/resources/v1beta1"
)

// Module definition
m.#Module

// Module metadata — modulePath is the COMPLETE CUE module path including the
// major, byte-identical to cue.mod's module field and identity/identity.cue;
// fqn/registryPath/uuid derive from it.
metadata: {
	name:        "seafile"
	modulePath:  id.ModulePath
	version:     id.Version
	description: "Seafile Community Edition - self-hosted file sync and share with MariaDB and Memcached"
}

// Schema only. Defaults equal the legacy module's, except where a field
// names a site (hostname, admin email, storage class): those have no default.
#config: {
	// Seafile server image (Community Edition). The default tag is a moving
	// tag, as in the legacy module: pin a digest for a repeatable pod.
	image: res.#Image & {
		repository: string | *"seafileltd/seafile-mc"
		tag:        string | *"11.0-latest"
		digest:     string | *""
	}

	// MariaDB image. The data directory is written by this version; a major
	// downgrade of an existing volume is not supported by MariaDB.
	mariadbImage: res.#Image & {
		repository: string | *"mariadb"
		tag:        string | *"10.11"
		digest:     string | *""
	}

	// Memcached image.
	memcachedImage: res.#Image & {
		repository: string | *"memcached"
		tag:        string | *"1.6.18"
		digest:     string | *""
	}

	// Image of the two init containers: the one that waits for MariaDB and the
	// one that patches seahub_settings.py. Needs `sh`, `nc`, `grep` and `printf`.
	initImage: res.#Image & {
		repository: string | *"busybox"
		tag:        string | *"1.37"
		digest:     string | *""
	}

	// Memory budget of Memcached in megabytes (-m).
	cacheMemoryLimit: int & >=64 | *256

	// Container timezone (TZ database format), sent as TIME_ZONE.
	timezone: string | *"Europe/Stockholm"

	// Public hostname Seafile advertises (SEAFILE_SERVER_HOSTNAME). It also
	// builds the https URLs written into seahub_settings.py. No default: a
	// placeholder hostname would produce broken download links.
	seafileServerHostname!: string & !=""

	// Initial admin account, created on first boot only (SEAFILE_ADMIN_EMAIL).
	// On an existing database the value is inert.
	adminEmail!: string & !=""

	// Password of the initial admin account. Used on first boot only; changing
	// it later does not change the account's password. A plain string until the
	// catalog has a secret type for container env: keep the value out of git
	// (an encrypted values file, or injection at build time).
	adminPassword!: string & !=""

	// MariaDB root password, shared by MariaDB (MARIADB_ROOT_PASSWORD) and the
	// Seafile server (DB_ROOT_PASSWD). MariaDB reads it only when it creates
	// the data directory, so changing it later does not re-key the existing
	// root account: change the password in MariaDB first (see
	// DEPLOYMENT_NOTES.md). Plain string, same handling as adminPassword.
	dbRootPassword!: string & !=""

	// Persistent storage. `data` holds Seafile libraries, file blocks and the
	// generated configuration (mounted at /shared); `database` holds the
	// MariaDB data directory (mounted at /var/lib/mysql). Both claims are
	// ReadWriteOnce. A claim's storage class is fixed once it is bound, so set
	// the class the existing claim already has.
	storage: {
		data: {
			size:          string | *"100Gi"
			storageClass!: string & !=""
		}
		database: {
			size:          string | *"10Gi"
			storageClass!: string & !=""
		}
	}

	// How the two StatefulSets replace their pod on a template change.
	// RollingUpdate replaces the pod at once when the template changes;
	// OnDelete leaves the running pod alone until it is deleted by hand, which
	// gives control over when the web UI and the database restart.
	updateStrategy: "RollingUpdate" | "OnDelete" | *"RollingUpdate"

	// Kubernetes Service type of the Seafile web UI.
	serviceType: "ClusterIP" | "NodePort" | "LoadBalancer" | *"ClusterIP"

	// Optional Gateway API HTTPRoute for the web UI. TLS ends at the gateway:
	// the pod serves plain HTTP on port 80.
	httpRoute?: {
		hostnames: [...string]
		gatewayRef?: {
			name:       string
			namespace?: string
		}
	}

	// Resource requests and limits of the Seafile server container.
	resources?: res.#ResourceRequirementsSchema

	// Resource requests and limits of the MariaDB container.
	mariadbResources?: res.#ResourceRequirementsSchema
}

// debugValues exercises the full #config surface for local `cue vet` / `cue eval`.
// The passwords are placeholders, not credentials.
debugValues: {
	image: {
		repository: "seafileltd/seafile-mc"
		tag:        "11.0-latest"
		digest:     ""
		pullPolicy: "IfNotPresent"
	}
	mariadbImage: {
		repository: "mariadb"
		tag:        "10.11"
		digest:     ""
		pullPolicy: "IfNotPresent"
	}
	memcachedImage: {
		repository: "memcached"
		tag:        "1.6.18"
		digest:     ""
		pullPolicy: "IfNotPresent"
	}
	initImage: {
		repository: "busybox"
		tag:        "1.37"
		digest:     ""
		pullPolicy: "IfNotPresent"
	}
	cacheMemoryLimit:      256
	timezone:              "Europe/Stockholm"
	seafileServerHostname: "seafile.example.com"
	adminEmail:            "admin@example.com"
	adminPassword:         "debug-admin-password-change-me"
	dbRootPassword:        "debug-db-root-password-change-me"
	storage: {
		data: {
			size:         "100Gi"
			storageClass: "standard"
		}
		database: {
			size:         "10Gi"
			storageClass: "standard"
		}
	}
	updateStrategy: "RollingUpdate"
	serviceType:    "ClusterIP"
	httpRoute: {
		hostnames: ["seafile.example.com"]
		gatewayRef: {
			name:      "example-gateway"
			namespace: "gateway-system"
		}
	}
	resources: {
		requests: {cpu: "250m", memory: "512Mi"}
		limits: {cpu: "2000m", memory: "2Gi"}
	}
	mariadbResources: {
		requests: {cpu: "100m", memory: "256Mi"}
		limits: {cpu: "1000m", memory: "1Gi"}
	}
}
