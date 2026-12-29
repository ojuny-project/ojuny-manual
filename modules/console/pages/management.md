# Console management

> Status: the management services, setup app and check app are implemented. The template is not hardware-tested, and the web GUI and device management have no recorded end-to-end run on console hardware.

## What this covers

How to manage the console remotely: the console-specific management defaults and security decisions, and the console defaults for the LAN cache and Nix settings. Tool option tables and security models belong to nix-web-gui in nix-web-gui, nix-connect in nix-connect and nix-cache-discovery in nix-cache-discovery. It does not cover controller and Steam configuration or anti-cheat.

## Settings surface

The console has no desktop and does not ship `nix-settings-gui`. Every settings page is a `@menu` module under `modules/`, and `nix-web-gui` is the browser settings surface. The console integration sets its rebuild command to `sudo ojuny rebuild` in `/etc/nix-settings-gui/integration.json`. The template does not add a passwordless rebuild helper; manual rebuild semantics belong to Build and rebuild in cli.

## Console management defaults

| Service or option | Console default |
| --- | --- |
| `nix-web-gui` | Enabled; listens on `0.0.0.0` port `8787`; firewall port open; remote access on; `allowedGroups = [ "wheel" ]`. |
| `nix-connect` | Enabled; information port `5060`, control port `5061` and SSH port `22` open on the LAN; automatic LAN discovery on. |
| `nix-cache-discovery` | Off by default. When enabled, the Nix settings page exposes the LAN cache with port `5055`. |
| Nix settings | Unfree packages allowed for Steam, NVIDIA drivers and proprietary software. Build jobs and cores default to `auto` and `0`, unlike the mainline template's hardware-derived caps. |

Open the browser settings GUI from a phone or another computer on the LAN at `http://<console-address>:8787/` and sign in with a device account in `wheel`. The `nix-connect` registration repository is `path:${OJUNY_REPO_PATH}`, the registration host is the configured hostname, and the registration branch resolves from the checked-out branch of the installed repository; `ncon` is its command-line client.

See nix-web-gui in nix-web-gui for the full option table, PAM model and security details; nix-connect in nix-connect for device discovery, pairing and management; nix-cache-discovery in nix-cache-discovery for LAN cache behavior and options; and Nix settings in core for the Nix settings page and its defaults.

## Console security decisions

- `nix-web-gui` is a root service account frontend; any signed-in member of an allowed group can edit the flake and invoke the configured rebuild. Authentication is a device account over PAM, with no repository token or separate web GUI account database.
- Binding a non-loopback address requires remote access enabled and a non-empty allowed group list. The default `wheel` group is the only allowed group.
- The web listener is plain HTTP. Put a TLS reverse proxy in front and enable `secureCookie` when access leaves a trusted LAN, or restrict the listener to loopback and close the firewall port.
- The console account can rebuild through a settings apply command only when one is configured.
- Default firewall openings: `nix-web-gui` opens 8787, `nix-connect` opens its information, control and SSH ports, KDE Connect opens ports 1714 to 1764, and enabled casting receivers open their ports. Review and restrict these when the console is not on a trusted LAN; casting receiver ports are listed in Casting receiver in Controllers and Steam.

## Sources

- [Remote management documentation](https://github.com/ojuny-project/ojuny-console-template/blob/main/docs/management.md)
- [ojuny-console-template README](https://github.com/ojuny-project/ojuny-console-template#readme)
- [Nix settings page](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/02-core/08-nixsettings.nix)
- [Setup script](https://github.com/ojuny-project/ojuny-console-template/blob/main/scripts/setup.sh)
- [Template check](https://github.com/ojuny-project/ojuny-console-template/blob/main/scripts/check-template.py)
- [nix-connect README](https://github.com/ojuny-project/nix-connect#readme)
- [ojuny-cli README](https://github.com/ojuny-project/ojuny-cli#readme)
