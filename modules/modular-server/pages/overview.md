# Modular server

> Status: implemented in the repository. The integration fixture covers evaluation and CLI lifecycle flows; a full NixOS VM test is not part of the fixture run.

## What this covers

`ojuny-modular-server` is a headless NixOS server base configured by modules
from `ojuny-server-modules` and other server-modules repositories. It provides
the machine, web panel, dashboard, manual, theme, DNS, reverse proxy, Docker
engine, storage, cache discovery, loopback LDAP, `nix-connect` and the
`server-modules` catalog and installer widget. Optional services are installed
as thin pages from module repositories.

## Requirements

- NixOS with the `nix-command` and `flakes` experimental features enabled.
- `git` on `PATH`.
- `x86_64-linux`.
- A fork or clone of the repository for the target machine.
- At least one server-modules flake input. The default is
  `github:ojuny-project/ojuny-server-modules`.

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
themselves. A module owns its own service, daemon and container configuration.

## Panel, dashboard and manual

The panel uses `nix-web-gui` with the minimal widget set
(`withOjunyWidgets = false`). The server has no desktop widgets. The
`server-modules` widget is part of the web GUI product, not the desktop widget
set. The panel listens on `0.0.0.0:8787` by default, allows `wheel`, and its
settings integration file uses `sudo ojuny rebuild` as the rebuild command.
`ojuny.webui.flakePath` defaults to `ojuny.repoPath`, which defaults to
`repos/nix-flake` under the primary user's home.

Glance groups enabled services by `dashboard.category` and runs health checks
for services with `health.enable`. The manual landing page links to the server
manual, the upstream Ojuny manual and the module contract. The bare server name
redirects to the dashboard when the proxy is on.

The loopback LDAP directory is generated from the same normal accounts as the
home server template. It listens on `ldap://127.0.0.1:3893`, serves
`dc=ojuny,dc=lan`, reuses Linux password hashes in `{CRYPT}` form and skips
locked accounts. The hidden LDAP page owns its options.

## Install and first boot

Fork or clone the repository, then prepare the host:

```console
nix run .#setup
```

The setup app asks for the Git URL of your fork, lists the fork's branches and
asks for a branch. Press Enter for the repository default branch, or type a
branch name when the list is unavailable. Set `--branch <name>` or
`OJUNY_BRANCH=<name>` to skip the prompt:

```console
nix run .#setup -- --branch my-branch
OJUNY_BRANCH=my-branch nix run .#setup
```

The setup wrapper clones the fork, generates the hardware and bootloader
modules, writes the primary account and records the host name. The individual
apps are available when a step must be repeated:

```console
nix run .#prepare-repo -- --root <path> --username <name> --hostname <name>
nix run .#regenerate-hardware -- --root <path>
nix run .#generate-user -- --force
nix run .#create-new-system -- --hostname=<name>
nix run .#check
```

`prepare-repo` writes the user, host name, state version, time zone, locale and
keymap into the modules that declare them. `regenerate-hardware` writes the
hardware and bootloader modules and the facter report. `check` validates the
required modules, the host, Nix evaluation and the absence of the temporary
Ojuny SSH test key.

Generated files include `modules/01-users/00-user.nix`,
`modules/09-server/00-hardware.nix`, `modules/09-server/00-host.nix` and the
configuration values in `modules/02-core/01-configuration.nix`. Review them
after setup. Apply changes with `sudo ojuny rebuild`, or
`sudo ojuny rebuild boot` when boot mode is needed. Provisioning a blank
machine is handled by the Ojuny ISO or `nix-connect`; the repository supplies
the flake and the preparation apps those routes use.

The running system projects the flake path to `/etc/ojuny/flake-path`, sets
`OJUNY_REPO_PATH` and `OJUNY_FLAKE`, and installs `ojuny-cli` and the
`server-modules` CLI.

## Network and storage behavior

DNS and proxy derive everything from `ojuny.services`. Services are addressed
as `<hostName>.<server-host-name>.<ojuny.domain>`. Direct service ports open on
the primary interface; proxy services use 80 and 443; local services are not
opened; DNS always opens 53; the VPN opens its UDP port when enabled.

The Mounts page manages data filesystems and disk maintenance. The Shares page
manages NFS exports and SFTP access. NFS and SFTP are disabled by default and
create share groups automatically. There is no SMB module in the base.

## Limits

- One server. No high-availability cluster.
- No backup modules and no `ojuny.backup` option.
- No Docker settings page or Docker container editor; a module owns its own
  container configuration.
- No arbitrary module URL entry; the flake input is the registration.
- No repository clone cache; the catalogue reads locked store paths.
- No signature verification of module repositories.
- No automatic port forwarding for the VPN.
- No silent page rewrite after a priority or policy change.
- No module code execution during preview.
- No backend copy into the base repository.
- No public multi-tenant hosting.
- The integration fixture asserts evaluation, manifest, catalogue, CLI flows
  and orphaned-page behavior. It does not run the full NixOS VM test (PAM
  login, DNS resolution, proxy reachability, firewall behavior and Docker
  daemon), which remains a separate gate.

## Sources

- [ojuny-modular-server README](https://github.com/ojuny-project/ojuny-modular-server/blob/main/README.md)
- [Install and first boot](https://github.com/ojuny-project/ojuny-modular-server/blob/main/docs/install.md)
- [Services](https://github.com/ojuny-project/ojuny-modular-server/blob/main/docs/services.md)
- [Network](https://github.com/ojuny-project/ojuny-modular-server/blob/main/docs/network.md)
- [Integration fixture](https://github.com/ojuny-project/ojuny-modular-server/blob/main/tests/integration/README.md)
- [Base design](https://github.com/ojuny-project/ojuny-modular-server/blob/main/docs/design/01-base-server.md)
