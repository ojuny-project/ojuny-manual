# Home server template

> Status: implemented in the repository. No full end-to-end install run is recorded.

## What this covers

`ojuny-home-server-template` is a forkable NixOS flake for a single headless
home NAS and server. It provides the base server, the `nix-web-gui` panel,
the Glance dashboard, a web copy of the manuals, loopback LDAP for services,
and a set of optional service pages that stay off until enabled.

Provisioning and installation belong to the Ojuny ISO or `nix-connect`. This
repository supplies the flake and the preparation apps those routes call. It
does not partition disks, install NixOS, or provide `nixos-anywhere`.

## Core contents

Only what the server and panel need is on by default:

- `nix-web-gui` on port 8787 with PAM login and `withOjunyWidgets = true`.
- Glance on port 8082 with service links and health checks.
- A manual web page on port 8083 serving this template manual and the
  upstream Ojuny manual.
- dnsmasq on port 53 for local service names.
- Caddy on ports 80 and 443 with generated virtual hosts.
- `nix-connect` for LAN discovery, pairing and SSH access.
- Shared PostgreSQL and MariaDB instances.
- A loopback OpenLDAP directory on port 3893 generated from normal accounts.
- `ojuny-cli` and `ojuny-patches-cli` installed system-wide.

Optional services cover Docker, Glances, Prometheus and Grafana, Nextcloud,
Collabora, Pi-hole, a CVE scanner, Hydra, a LAN cache, a media stack, restic
backups and NFS, SFTP and database management. See [Services](services.md).

## Panel, dashboard and manual

The panel is `nix-web-gui`. The page enables `withOjunyWidgets = true`, so
Ojuny widgets such as the Docker container editor are available. Login uses
PAM against `users.users`; `ojuny.webui.allowedGroups` defaults to `wheel`.
The panel offers the flake path from `ojuny.repoPath` (relative to the primary
account's home or absolute) and writes `sudo ojuny rebuild` into the settings
integration file. The panel listens on `0.0.0.0:8787` by default and its
internal subdomain is `webui`.

The internal LDAP page is hidden and always on. Its advanced settings appear
under **Show hidden** in the panel.

Glance is separate from the panel. It groups enabled services into bookmarks
by `dashboard.category` and creates a compact monitor widget from health checks.
The dashboard registers itself as `dashboard` and is LAN-only through the
proxy.

The manual is a small Python HTTP server serving a combined site. The landing
page links to the template manual built from `docs/` and the upstream
`ojuny-manual` book. Its internal subdomain is `manual`. The bare
`<hostname>.<domain>` host redirects to the dashboard.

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

The backend generates `/var/lib/ojuny/ldap/admin-password` and the root DN
hash, and writes Grafana's LDAP configuration when Grafana is enabled. The
bind credential is also used by Nextcloud, Jellyfin and the VPN portal. Web
SSO protocols require HTTPS, so the template uses LDAP over loopback instead.

## Nextcloud credentials

Nextcloud is off by default. When enabled it uses the loopback LDAP directory
for Users page accounts and creates a local `admin` fallback account. The
generated password is stored in `/var/lib/ojuny/nextcloud/admin.env` and can be
printed with:

```console
ojuny-server password get nextcloud
```

Change the Nextcloud admin password in the Nextcloud UI; `ojuny-server
password set` and `rotate` refuse that service. Enabling Office adds Collabora
for document editing.

## Install routes

The template follows the regular Ojuny template module contract. Installers
and `nix-connect` locate generated content by module name:

| Content | Module |
| --- | --- |
| System settings | `flake.modules.nixos.system-configuration` |
| User account | `flake.modules.nixos.users` |
| Host imports | `flake.modules.nixos.host-imports` |
| Hardware | `flake.modules.nixos.system-hardware` |
| Bootloader | `flake.modules.nixos.system-bootloader` |
| Hardware quirks | `flake.modules.nixos.system-hardware-quirks` |
| Host | `flake.nixosConfigurations.<host>` |

`ojuny.repoPath` is projected to `/etc/ojuny/flake-path` and exported as
`OJUNY_REPO_PATH` and `OJUNY_FLAKE`. The `/etc/ojuny/flake-source` link points at
the evaluated flake.

The flake exposes these preparation apps:

```console
nix run .#prepare-repo -- --root <path> ...
nix run .#regenerate-hardware -- --root <path> ...
nix run .#setup
nix run .#check
```

`prepare-repo` prepares a clone in place or copies the template into an empty
root, writing user, hostname, state version, time zone, locale and keymap into
the modules that declare them. `regenerate-hardware` writes the hardware and
bootloader modules and the facter report.

`setup` is the interactive fork path. It asks for the Git URL of your fork and
the clone location (default `~/repos/nix-flake`), lists the fork's branches and
asks for a branch, then runs the hardware, user and host generators. Branch can
also be set with `--branch <name>`, `-b <name>` or `OJUNY_BRANCH=<name>`. The
clone target must not already exist. The script adds generated files to Git
and offers a rebuild. Provisioning a blank machine is not part of this app.

`ojuny-bootorder` is allowed by the contract but not required here; the ISO and
`nix-connect` fall back to their bundled helper.

Apply changes with `sudo ojuny rebuild`, or `sudo ojuny rebuild boot` when the
new generation should only become default on the next boot. `nix run .#check`
validates required modules, the host, Nix evaluation and rejects the temporary
Ojuny SSH test key. Do not edit generated hardware, bootloader, facter,
hardware-quirks or user files by hand; regenerate hardware with
`nix run .#regenerate-hardware` and edit pages through the panel or another
normal module.

## Limits

- One headless home server, not a high-availability cluster or a multi-tenant
  host.
- No RAID or ZFS pool management; data disks are mounted directly.
- No AdGuard Home provider, OnlyOffice provider, live migration or automatic
  port forwarding.
- No silent disk erasure or built-in factory-reset flow.
- The repository README's scope list still says no Prometheus/Grafana stack.
  The source contains an optional monitoring module that runs Glances,
  Prometheus and Grafana when enabled, and `docs/services.md` lists them; the
  README bullet is stale.
- The panel handoff for moving the Docker widget into the base widget set is a
  design document, not an implementation in this template. The template keeps
  `withOjunyWidgets = true`.

## Sources

- [ojuny-home-server-template README](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/README.md)
- [Install and template contract](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/docs/install.md)
- [Services](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/docs/services.md)
- [Panel backend](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/backend/02-core/02-webui-backend.nix)
- [LDAP backend](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/backend/01-users/03-ldap-backend.nix)
- [Nextcloud backend](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/backend/03-services/01-nextcloud-backend.nix)
- [nix-web-gui handoff](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/docs/nix-web-gui-changes.md)
