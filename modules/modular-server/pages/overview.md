# Modular server

> Status: implemented in the repository. The integration fixture covers evaluation and CLI lifecycle flows; a full NixOS VM test is not part of the fixture run.

## What this covers

`ojuny-modular-server` is a headless NixOS server base configured by modules
from `ojuny-server-modules` and other server-modules repositories. It provides
the machine, web panel, dashboard, manual, theme, DNS, reverse proxy, Docker
engine, storage, cache discovery, loopback LDAP, `nix-connect` and the
`server-modules` catalog and installer widget. Optional services are installed
as pages from module repositories.

## Requirements

Generic setup prerequisites are on `Setup script install` in `install`. This
template is `x86_64-linux` only and requires at least one server-modules flake
input. The default is `github:ojuny-project/ojuny-server-modules`.

## Base services and defaults

The base enables:

| Service | Default | Notes |
| --- | --- | --- |
| Web panel | on | `nix-web-gui` on port 8787, PAM login, `withOjunyWidgets = false` |
| Dashboard | on | Glance on port 8082 with links and health checks |
| Manual | on | Server manual and upstream Ojuny manual on port 8083 |
| DNS | on | dnsmasq on port 53, top-level domain `lan` |
| Reverse proxy | on | Caddy on HTTP 80 and public HTTPS 443 |
| Docker engine | on | Always on, `journald` log driver, `live-restore`; no Docker page or containers |
| LDAP | on | Loopback OpenLDAP on port 3893 |
| `nix-connect` | on | Discovery, pairing and SSH access on 5060, 5061 and 22 |
| Server modules page | on | Canonical repository enabled, additional registries disabled |
| Theme | on | Stylix palette projected to the panel |

These are present but disabled by default:

- WireGuard VPN portal.
- Mounts and shares (NFS and SFTP).
- `nix-cache-discovery` LAN cache.
- Cache discovery and its page wrapper.
- Optional module pages from `ojuny-server-modules`.

The base does not include backup options or `ojuny.backup`, extra daemons, a
Docker settings page, a Docker container editor, or the optional service pages
themselves. It does not add the primary user to the `docker` group. A module
owns its own service, daemon and container configuration.

## Panel, dashboard and manual

The panel uses `nix-web-gui` with the minimal widget set
(`withOjunyWidgets = false`). The server has no desktop widgets. The
`server-modules` widget is part of the web GUI product, not the desktop widget
set. Panel options, login and sessions are on `nix-web-gui` in `nix-web-gui`.
The settings integration file uses `sudo ojuny rebuild`; `ojuny.webui.flakePath`
defaults to `ojuny.repoPath`, whose contract is on `Flake module contract` in
`core`.

Glance groups enabled services by `dashboard.category` and runs health checks
for services with `health.enable`. The manual landing page links to the server
manual, the upstream Ojuny manual and the module contract. The bare server name
redirects to the dashboard when the proxy is on.

The loopback LDAP directory is generated from normal accounts and listens on
`ldap://127.0.0.1:3893` with base `dc=ojuny,dc=lan`. It reuses Linux password
hashes in `{CRYPT}` form and skips locked accounts. The hidden LDAP page owns
its options; account mechanics are on `Users and accounts` in `users`.

## Install and first boot

Fork or clone the repository, then prepare an existing NixOS host with the
template setup app; prerequisites, branch prompts, individual preparation apps
and generated module names are on `Setup script install` in `install` and
`Flake module contract` in `core`. Apply changes with `sudo ojuny rebuild`;
rebuild modes are on `Build and rebuild` in `cli`.

Provisioning a blank machine is handled by the Ojuny ISO or `nix-connect`;
generic routes are on `Install routes overview` in `install`, and the repository
supplies the flake and the preparation apps those routes use. The running
system projects the flake path as described on `Flake module contract` in `core`
and installs `ojuny-cli` and the `server-modules` CLI.

## Network and storage behavior

DNS and proxy derive everything from `ojuny.services`. Services are addressed
as `<hostName>.<server-host-name>.<ojuny.domain>`. Direct service ports open on
the primary interface; proxy services use 80 and 443; local services are not
opened; DNS always opens 53; the VPN opens its UDP port when enabled.

The Mounts page manages data filesystems and disk maintenance. The Shares page
manages NFS exports and SFTP access. NFS and SFTP are disabled by default and
create share groups automatically. There is no SMB module in the base. The
generic Mounts page controls are on `Storage and mounts` in `storage`.

## Limits

- One server. No high-availability cluster or public multi-tenant hosting.
- No automatic port forwarding for the VPN.
- The integration fixture asserts evaluation, manifest, catalogue, CLI flows
  and orphaned-page behavior. It does not run the full NixOS VM test (PAM
  login, DNS resolution, proxy reachability, firewall behavior and Docker
  daemon), which remains a separate gate.

Base omissions are listed under Base services and defaults. Module system
limits are on [Server modules](modules.md).

## Sources

- [ojuny-modular-server README](https://github.com/ojuny-project/ojuny-modular-server/blob/main/README.md)
- [Install and first boot](https://github.com/ojuny-project/ojuny-modular-server/blob/main/docs/install.md)
- [Services](https://github.com/ojuny-project/ojuny-modular-server/blob/main/docs/services.md)
- [Network](https://github.com/ojuny-project/ojuny-modular-server/blob/main/docs/network.md)
- [Integration fixture](https://github.com/ojuny-project/ojuny-modular-server/blob/main/tests/integration/README.md)
- [Base design](https://github.com/ojuny-project/ojuny-modular-server/blob/main/docs/design/01-base-server.md)
