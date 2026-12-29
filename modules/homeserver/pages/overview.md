# Home server template

> Status: implemented in the repository. No full end-to-end install run is recorded.

## What this covers

`ojuny-home-server-template` is a forkable NixOS flake for a single headless
home NAS and server. It provides the base server, the `nix-web-gui` panel,
the Glance dashboard, a web copy of the manuals, loopback LDAP for services,
and a set of optional service pages that stay off until enabled.

Provisioning and installation belong to the Ojuny ISO or `nix-connect`; generic
routes are on `Install routes overview` in `install`. This repository supplies
the flake and the preparation apps those routes call. It does not partition
disks or install NixOS.

## Core contents

Only what the server and panel need is on by default: `nix-web-gui`, Glance,
the manual, dnsmasq, Caddy, `nix-connect`, shared PostgreSQL and MariaDB, and
the loopback LDAP directory. `ojuny-cli` and `ojuny-patches-cli` are installed
system-wide. The default service table, optional services and service notes
are on [Services](services.md); default ports are on [Network](network.md).

## Panel, dashboard and manual

The panel is `nix-web-gui`. The template enables `withOjunyWidgets = true` and
registers the internal subdomain `webui`. Login uses PAM against `users.users`;
`ojuny.webui.allowedGroups` defaults to `wheel`. The panel offers the flake path
from `ojuny.repoPath` and writes `sudo ojuny rebuild` into the settings
integration file. The internal LDAP page is hidden and always on; its advanced
settings appear under **Show hidden**. Panel options, sessions and security are
described on `nix-web-gui` in `nix-web-gui`.

Glance is separate from the panel. It groups enabled services into bookmarks
by `dashboard.category` and creates a compact monitor widget from health checks.
The dashboard registers itself as `dashboard` and is LAN-only through the
proxy.

The manual is a small Python HTTP server serving a combined site built from
`docs/` and the upstream `ojuny-manual` book. Its internal subdomain is
`manual`. The bare `<hostname>.<domain>` host redirects to the dashboard.

## LDAP bridge

Services authenticate against a loopback OpenLDAP directory:

```text
ldap://127.0.0.1:3893
dc=ojuny,dc=lan
```

Each normal account with a usable password becomes an LDAP entry. The entry
reuses the Linux password hash in `{CRYPT}` form:

```text
userPassword: {CRYPT}<users.users.<name>.hashedPassword>
```

OpenLDAP is built with crypt support, so it validates the same yescrypt or
SHA-512 hash as PAM. There is no second password, enrollment step, separate
user database or certificate. Accounts with a locked or empty password are
skipped, and a warning appears when no usable account exists. Group membership
is exposed through POSIX groups and an `ojunyMemberOf` attribute.

The backend generates `/var/lib/ojuny/ldap/admin-password` and
`/var/lib/ojuny/ldap/root-pw-hash`, and the `ojuny-ldap-secrets` service
regenerates the client configuration on activation. It also writes Grafana's
LDAP configuration when Grafana is enabled, so Grafana must reload that file
after a credential change. The bind credential is also used by Nextcloud,
Jellyfin and the VPN portal. Web SSO protocols require HTTPS, so the template
uses LDAP over loopback instead.

## Nextcloud

Nextcloud is off by default and uses the loopback LDAP directory when enabled.
Its configuration and admin credential handling are on [Services](services.md).

## Install routes

The template follows the regular Ojuny template module contract. Generated
module names and preparation applications are described on `Flake module
contract` in `core`; the fork and setup procedure is on `Setup script install`
in `install`.

## Limits

- One headless home server, not a high-availability cluster or a multi-tenant
  host; no live migration.
- No automatic port forwarding and no silent disk erasure or built-in
  factory-reset flow. Generic reset and recovery routes are on `Lifecycle
  operations` in `lifecycle` and `Recovery` in `recovery`.
- The repository README's scope list still says no Prometheus/Grafana stack.
  The source contains an optional monitoring module that runs Glances,
  Prometheus and Grafana when enabled, and `docs/services.md` lists them; the
  README bullet is stale.
- The panel handoff for moving the Docker widget into the base widget set is a
  design document, not an implementation in this template. The template keeps
  `withOjunyWidgets = true`.

Service, network, storage, backup and recovery limits are on their own pages:
[Services](services.md), [Network](network.md), [Storage](storage.md),
[Backup](backup.md) and [Recovery](recovery.md).

## Sources

- [ojuny-home-server-template README](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/README.md)
- [Install and template contract](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/docs/install.md)
- [Services](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/docs/services.md)
- [Panel backend](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/backend/02-core/02-webui-backend.nix)
- [LDAP backend](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/backend/01-users/03-ldap-backend.nix)
- [Nextcloud backend](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/backend/03-services/01-nextcloud-backend.nix)
- [nix-web-gui handoff](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/docs/nix-web-gui-changes.md)
