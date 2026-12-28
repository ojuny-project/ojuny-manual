# Console management

> Status: the management services, setup app and check app are implemented. The template is not hardware-tested, and the web GUI and device management have no recorded end-to-end run on console hardware.

## What this covers

How to manage the console remotely: the `nix-web-gui` browser settings surface and its defaults, `allowedGroups`, `nix-connect` device discovery and management, the LAN cache, installing and verifying with the setup and check apps, rebuilds through the `ojuny` CLI, and the security limits. It does not cover controller and Steam configuration or anti-cheat.

## Settings surface

The console has no desktop and does not ship `nix-settings-gui`. Every settings page is a `@menu` module under `modules/`, and `nix-web-gui` is the browser settings surface. It scans the `@menu` and `@option` annotations and writes the configuration files through its settings backend. The Nix settings page owns the management services.

The console integration sets its rebuild command to `sudo ojuny rebuild` in `/etc/nix-settings-gui/integration.json`. The template does not add a passwordless rebuild helper; the console account can rebuild through a settings apply command only when an apply command is configured. On the installed system, prefer the `ojuny` CLI for manual rebuilds:

```sh
sudo ojuny rebuild          # build and switch the running system
sudo ojuny rebuild boot     # build and make the new generation the boot default
```

The setup app offers a boot-mode rebuild when it finishes. Its setup flow asks for the fork URL, optional branch, clone location and hostname, runs `generate-hw`, `generate-user` and `create-new-system`, adds the generated files to Git, and has no desktop pre-build target list. Generated files are `modules/05-system/00-hardware.nix`, `modules/01-users/01-user.nix`, `modules/05-system/00-host.nix` and the hostname and repository path in `modules/05-system/01-configuration.nix`; the facter report is `modules/facter.json` when the probe succeeds.

Before installing or after changing the fork, check it:

```sh
nix run .#check
nix run .#check -- --system
```

The check validates the required files and module declarations, at least one host, and that annotated page option values are bare attributes. `--system` evaluates the system toplevel and requires generated hardware. `--static` skips Nix evaluation.

## nix-web-gui

`services.nix-web-gui.enable` installs the browser settings GUI. It is enabled by default. Open it from a browser on the phone or another computer on the LAN, or add it as a web app on the Web apps page:

```text
http://<console-address>:8787/
```

Defaults on the Nix settings page:

| Option | Default | Behavior |
| --- | --- | --- |
| Web settings GUI | on | Serves `nix-web-gui`, the console settings surface. |
| Listen address | `0.0.0.0` | Binds all interfaces so the console is reachable from the LAN. Set `127.0.0.1` to restrict it to the console. |
| Port | `8787` | HTTP listener port. |
| Open firewall | on | Opens the listener port in the firewall. Close it to stop LAN access. |
| Allow remote access | on | Allows binding a non-loopback address. Binding a non-loopback address requires this to be on and a non-empty `allowedGroups`. |
| Allowed groups | `wheel` | Device groups allowed to sign in over PAM. Sign-in is restricted to the listed groups. |

Authentication is a device account over PAM; there is no repository token. The service is a root service account frontend: a signed-in user can edit the flake and rebuild. Restrict the listen address to loopback or close the firewall port when LAN access is not wanted. For anything beyond a trusted LAN, put a TLS reverse proxy in front and enable `secureCookie`. Do not expose the plain HTTP listener to an untrusted network.

## nix-connect

`services.nix-connect.enable` discovers and manages NixOS devices on the LAN. It is enabled by default.

| Option | Default | Behavior |
| --- | --- | --- |
| Device management | on | Enables LAN discovery and device management. |
| Device management GUI | on | Installs the nix-connect GUI for pairing and managing devices. |
| Information port | `5060` | Public, signed device information port. |
| Control port | `5061` | mTLS control port for paired devices. |
| Open firewall | on | Opens the information, control and SSH ports on the LAN. |
| Detect LAN automatically | on | Uses the current subnet for discovery. Fixed ranges are hidden while this is on. |
| Discovery ranges | `192.168.0.0/16` | Fixed ranges used when automatic detection is off. |
| Discovery interval | `600` s | Seconds between scans for other devices. |

The registration repository is `path:${OJUNY_REPO_PATH}` and the registration host is the configured hostname; the registration branch resolves from the checked-out branch of the installed repository. `ncon` is the command-line client. The service opens its information, control and SSH ports on the LAN while `Open firewall` is on. Disable device management or close its firewall access when LAN management is not wanted.

## LAN cache and Nix settings

`services.nix-cache-discovery.enable` is off by default. When enabled it shares built store paths with other devices on the LAN and can be the only substituter. The Nix settings page also exposes the LAN cache port (default 5055), discovery ranges and interval, receive-only mode, exclusive mode with fallback substituters and signature verification.

Other Nix settings defaults include unfree packages allowed (needed by Steam, NVIDIA drivers and proprietary software), trusted users `@wheel`, experimental features `nix-command` and `flakes`, substituters `https://cache.nixos.org/` and `https://nix-cache.duxlabs.dev` with their trusted keys, sandbox builds on, import from derivation on, daemon timeouts, store auto-optimisation, periodic store optimisation, automatic garbage collection weekly with `--delete-older-than 30d`, and extra `nix.conf` lines under Advanced. Build jobs and cores default to `auto` and 0, unlike the mainline template's hardware-derived caps.

## Security limits

- The web GUI is a root service account frontend. `allowedGroups` restricts sign-in, but any signed-in member of an allowed group can edit the flake and invoke the configured rebuild.
- Binding a non-loopback address requires `Allow remote access` and a non-empty allowed group list. The default `wheel` group is the only allowed group.
- The web listener is plain HTTP. Put a TLS reverse proxy in front and enable `secureCookie` when access leaves a trusted LAN, or restrict the listener to loopback and close the firewall port.
- There is no repository token and no separate web GUI account database; authentication is PAM against device accounts.
- The console account can rebuild through a settings apply command only when one is configured. The template does not add a passwordless rebuild helper.
- `nix-connect` opens its information, control and SSH ports by default, KDE Connect opens ports 1714 to 1764 by default, and the web GUI opens 8787 by default. Review the firewall pages on the Settings side if the console is not on a trusted LAN.
- There is no recorded hardware test for remote management, and the default services are meant to be restricted when LAN access is not desired.

## Sources

- [Remote management documentation](https://github.com/ojuny-project/ojuny-console-template/blob/main/docs/management.md)
- [ojuny-console-template README](https://github.com/ojuny-project/ojuny-console-template#readme)
- [Nix settings page](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/02-core/08-nixsettings.nix)
- [Setup script](https://github.com/ojuny-project/ojuny-console-template/blob/main/scripts/setup.sh)
- [Template check](https://github.com/ojuny-project/ojuny-console-template/blob/main/scripts/check-template.py)
- [nix-connect README](https://github.com/ojuny-project/nix-connect#readme)
- [ojuny-cli README](https://github.com/ojuny-project/ojuny-cli#readme)
