## Context

Two new directories, `lldap/` and `authelia/`, and the two release-please files. Patterns in use from
`DESIGN_PATTERNS.md`: ConfigMap rendering (5), hoisted guards (6), `debugValues` (11), trait composition (12), module
identity (13) and "Secrets by reference" (1), in the form with files and a checked copy in memory that `forgejo` uses.

Two modules and not one: an End-user can have another LDAP server, or use LLDAP for programs that ask it directly.

## Goals / Non-Goals

**Goals:** nobody gets in by a forgotten setting or an empty key; a restart, an update and a restore lose no account;
no secret value outside the Secret and the memory of the pod; the pod runs under the Pod Security level `restricted`.

**Non-Goals:** more than one copy, a database outside the pod, a backup.

## Decisions

### Order of the pod, in both modules

```text
init: before-start   beforeStart.script, only when set. sh -e, working folder /data, no Secret
init: setup          checks each key of the Secret and copies it to memory. In lldap: groups and programs
main: the server     reads the copies
```

- `before-start` MUST run before `setup`, so that a script can put a restored database in place. It runs at every
  start and looks for its own reason to act. When it fails, the pod does not go on.
- Only `setup` mounts the Secret: when only the server restarts, a Secret that changed meanwhile would else get past
  the checks.

### Empty keys are refused

`setup` refuses a key that is missing, empty or too short, and names it. Neither program does that for all of its keys:
LLDAP runs with an empty `JWT_SECRET`, and Authelia with an empty `SESSION_SECRET`, `OIDC_HMAC_SECRET` or
`SMTP_PASSWORD`, all without a word. With an empty `JWT_SECRET` anybody can sign a token for the administrator.

### lldap: groups and programs

`setup` starts LLDAP on the loopback address only, with the same database, makes what is missing through its own API,
and stops it. So a probe never stops the change of the database halfway, and nothing reaches a half-made server.

- A group in `groups` is made when it is missing. None is taken away, and no member is touched.
- A program gets an account, the password of the Secret at each start, and exactly one of LLDAP's own groups:
  `lldap_strict_readonly` (`read`) or `lldap_password_manager` (`set-passwords`, which a login page needs to reset a password).
  LLDAP does not let the second one set the password of an administrator.
- The password of `admin` is set to `ADMIN_PASSWORD` at each start, so the Secret always opens the page with the
  accounts, also after a restore.

### authelia: settings

`settings` is an open struct with Authelia's names. It is rendered as `settings.json`, and what the module sets itself as
`module.json`. Authelia puts both together, and the later one wins. Two files and not one struct, because the
refusals in `settings` would else meet what the module sets. What the module sets is refused in `settings` with `error()` and a
text that names what to use. Authelia itself refuses a name that it does not know.

`setup` ends with `authelia config validate` over all files. So a wrong setting, and a key that is no whole RSA key, stop the pod
before the server starts, with the reason in one place.
It sees `/data` too, read-only: a setting may name a file there, such as `certificates_directory`, and `before-start` can put it there.

The configuration is an immutable ConfigMap, so another value makes a new pod. `OIDC_PRIVATE_KEY` cannot come from the
environment. `setup` writes it into one more file, in memory. Authelia's template filter stays
off, so a text of the End-user is never run as a template.

### authelia: who may sign in where

For each client the module writes one policy: `default_policy: deny`, and for each of its `groups` one rule with `one_factor` or
`two_factor`. `secondFactor` is true when it is not set. The module sets `consent_mode: implicit`, because the End-user owns both sides.

Authelia can also be asked by a gateway for each request (`access_control`). Nothing in this module uses that. Without
rules Authelia accepts only a policy that lets every account in, so the module adds one rule for its own host name, and
everything else is denied. `settings: access_control` replaces both.

### authelia: mail

With `smtp` the startup check of the mail server is off: a mail server that is away would else keep everybody out.
Without `smtp` Authelia writes each mail into `/tmp/notification.txt` in the pod.

### Names

Component and volume give the claims `data-<instance>-lldap-0` and `data-<instance>-authelia-0`. Kubernetes never
changes a claim template, so these names are fixed for good, and the names of the Services too.

### Left out against the neighbours

`serviceType`, `port`, `timezone` and `logLevel`: nothing asks for them, and `settings` covers the last one.

## Research & Decisions

### Empty values
**Context**: what each program does with a key that is there and empty.
**Explored**: each key empty in turn, against LLDAP 0.6.4 and Authelia 4.39.28.
**Decision**: `setup` checks all of them.
**Rationale**: four keys passed without a word, see above.

### Rights
**Context**: the image of LLDAP starts as root and changes the owner of its files.
**Explored**: `/app/lldap run` directly, as user 1000 with a read-only root.
**Decision**: the official image without its entrypoint.
**Rationale**: it starts, makes its database and answers.

### Start without the LDAP server
**Context**: both pods start at the same time after a restart of the node.
**Explored**: Authelia without an LDAP server.
**Decision**: nothing in the module. Kubernetes starts it again.
**Rationale**: Authelia stops with an error that names the server.

## Risks / Trade-offs

- [Authelia keeps its sign-ins in memory] -> after a restart of the pod everybody signs in at the login page again. Services with a session of their own go on. `settings: session: redis` keeps them elsewhere.
- [Somebody can change the mail address of their own account on the page of LLDAP, also to one of another person] -> the README says to open that page for administrators only, and not to join accounts by address in a service.
- [`KEY_SEED` or `STORAGE_ENCRYPTION_KEY` is lost] -> no password, or no second factor, can be used any more. The README says to keep both apart from the volume, and that a restore needs them.
- [Somebody types wrong passwords for another person] -> Authelia pauses that account for 5 minutes after 3 tries. `settings: regulation` changes it.

## Durable decisions

- The names that never change, the order of the pod, and what to save and how to put it back: `lldap/DEPLOYMENT_NOTES.md` and `authelia/DEPLOYMENT_NOTES.md`.
