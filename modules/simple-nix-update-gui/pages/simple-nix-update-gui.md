# Simple Nix Update GUI

> Status: implemented GUI, per-user D-Bus state daemon, and NixOS module. The README still describes a root daemon on the system bus, while the module and configuration documentation run the daemon as a user service on the session bus. No end-to-end run is recorded in the repository documentation.

## What this covers

How the update checker compares the running system with a flake, how the daemon and GUI communicate, how it clones and rebuilds, what its options and template switches are, and which actions change the store or require privilege. It is a repository sync checker, not a package version updater.

## Enable it

In the mainline Ojuny template the tool is controlled from the **Updates** page. The **Tools** group has a **Simple Nix Update GUI** switch that sets `services.simple-nix-update-gui.enable`; the shipped value is `false`, so the daemon and tray do not run until the switch is enabled. Rebuild with `sudo ojuny rebuild`.

The template sets `services.simple-nix-update-gui.flakeUri` from the host module (the setup flow writes a `git+https://github.com/OWNER/REPO?dir=HOST` default) and lets the **Flake URI override** and **Clone path override** fields override it when non-empty. The **Updates** page also exposes the check interval, notification switch, nix-output-monitor switch, and tray autostart switch. The **System configuration** page has an advanced **Binaries** group with **Update GUI** and **Update GUI release tag** controls for `auto`, `source`, `latest`, or `tag`.

The flake input is `simple-nix-update-gui`; the module is `inputs.simple-nix-update-gui.nixosModules.default`. Enabling it installs the GUI, `nix-output-monitor`, a desktop launcher entry, `/etc/simple-nix-update-gui/settings.env`, two systemd user services (`simple-nix-update-gui-daemon` and, when `trayAutostart` is on, `simple-nix-update-gui-tray`), and a polkit rule. For temporary GUI execution from the flake:

```sh
nix run github:ojuny-project/simple-nix-update-gui
```

The flake also exposes a `simple-nix-update-gui-daemon` app for direct runs when the session bus and settings are available.

## Options and defaults

| Option | Type | Default | Purpose |
| --- | --- | --- | --- |
| `services.simple-nix-update-gui.enable` | boolean | `false` | Install the GUI and daemon and start the user units. |
| `services.simple-nix-update-gui.package` | package | the flake's `simple-nix-update-gui` package | GUI executable package. |
| `services.simple-nix-update-gui.daemonPackage` | package | the flake's `daemon` package | State daemon executable package. |
| `services.simple-nix-update-gui.flakeUri` | string | no default, required | Flake URI to evaluate, such as `git+https://...`, `github:owner/repo`, or `path:/etc/nixos`. |
| `services.simple-nix-update-gui.systemName` | null or string | `null` | NixOS configuration name; `null` uses `networking.hostName`. |
| `services.simple-nix-update-gui.busName` | string | `"org.simple_nix_update_gui.Daemon"` | Session bus name owned by the daemon and queried by the GUI. |
| `services.simple-nix-update-gui.checkInterval` | string | `"1h"` | Interval for daemon checks and GUI state polling; supports `s`, `m`, `h`, `d`. |
| `services.simple-nix-update-gui.autoNotify` | boolean | `true` | Let the GUI send a desktop notification when an update appears. |
| `services.simple-nix-update-gui.useNom` | boolean | `true` | Pipe rebuild output through `nix-output-monitor` when it is available. |
| `services.simple-nix-update-gui.clonePath` | string | `"$HOME/repos/nix-config"` | Local directory for cloning or pulling a `git+` flake URI before a rebuild; `$HOME` and `~` expand for the invoking user. |
| `services.simple-nix-update-gui.trayAutostart` | boolean | `true` | Start the GUI hidden with a status icon as a user service at session start. |

Both binaries resolve settings in the order CLI flag, environment variable (`SNU_FLAKE_URI`, `SNU_SYSTEM_NAME`, `SNU_CHECK_INTERVAL`, `SNU_BUS_NAME`, `SNU_AUTO_NOTIFY`, `SNU_USE_NOM`, `SNU_CLONE_PATH`), `/etc/simple-nix-update-gui/settings.env`, then builtin defaults. The module writes every setting explicitly so a launcher, tray, or terminal start sees the same values.

## What the daemon does

The module runs the daemon as a `systemd.user` service with `Type=dbus` on the session bus. It owns `settings.busName` at `/org/simple_nix_update_gui/Daemon` under the interface `org.simple_nix_update_gui.Daemon`. Running as the logged-in user is what lets `nix` and `git` use that user's credentials for private flake repositories.

The daemon runs a check at startup and then on its interval. A check:

1. Reads the active system target from `/run/current-system` (falling back to the resolved `/nix/var/nix/profiles/system` link).
2. Evaluates `<flakeUri>#nixosConfigurations.<systemName>.config.system.build.toplevel` with `nix eval --no-write-lock-file --option tarball-ttl 0 --raw`, with a 300 second ceiling.
3. Compares the two store paths. A difference means `has_update`; package versions are never read.

The exposed D-Bus methods are `CheckForUpdates`, `GetState`, `GetProgress`, and `IsRebootNeeded`; `CheckProgress` is a signal carrying evaluation stderr lines. State is JSON with `has_update`, `current_system`, `remote_system`, `last_error`, `last_check`, `flake_uri`, `system_name`, and `checking`. Only one check runs at a time. The daemon sends no desktop notifications because it has no session tray context.

## What the GUI does

The GUI is GTK4/libadwaita with an embedded VTE terminal. It polls the daemon on `checkInterval` and opens a progress pane with live evaluation output while a check runs. It shows the current and remote store paths, status, last check time, and store and disk usage. Store size is measured with `du` at low CPU priority and, when `ionice` is installed, idle I/O priority; disk totals come from `df` on `/nix/store`.

The window has these actions:

- **Check now** asks the daemon to start a check.
- Three rebuild buttons become available when an update is available: `build` (test rebuild only), `boot` (switch at next reboot), and `switch` (switch now).
- **Clean nix store** asks for confirmation, then runs `nix-collect-garbage --delete-older-than 30d`, `nix-collect-garbage`, and a switch rebuild in sequence. This permanently deletes generations older than 30 days before rebuilding.
- Notifications: when `autoNotify` is on, the GUI sends one notification on each false-to-true update transition, including the first sighting after startup.
- Tray: with `--tray` the GUI starts hidden, publishes a StatusNotifierItem icon with Open, Check now, and Quit, and closing the window hides it instead of exiting. Without `--tray`, closing the window exits.

Rebuild commands are run in the embedded terminal. For a `git+` URI, the command first clones or pulls the repository into `clonePath` as the invoking user. A `ref=` query selects a branch (fresh clone uses the branch, existing clone fetches, checks out, and pulls with `--ff-only`); `dir=` is appended to the local flake root; unknown query parameters are warned about and ignored. Non-`git+` URIs skip the clone step. `build` runs unprivileged; `boot` and `switch` run through `sudo` in the terminal so the password prompt appears there. With `useNom`, successful `nom` availability pipes output through `nix-output-monitor`, and privileged runs authenticate first with a throwaway `sudo` call so the prompt is not swallowed by the monitor. `HOME` is pinned to the invoking user for the command.

For a manual rebuild, use `sudo ojuny rebuild`. The GUI's own rebuild buttons call the system rebuild actions directly against the local flake path rather than the `ojuny` wrapper.

If the daemon is unavailable, the GUI shows an unavailable banner and says it is using local settings; it retries on the interval or from the banner/Retry action. It does not run its own flake evaluation while disconnected, and rebuild buttons are disabled until a daemon result is available.

## Security notes

The daemon runs as the logged-in user on the session bus, not as root. That matches the module and `docs/configuration.md`; the README's root system-bus description is older. The daemon evaluates the configured flake and may fetch its inputs. Rebuilds run as the user for `build` and through `sudo` in the terminal for `boot` and `switch`, so the terminal password prompt is the elevation boundary. The **Clean nix store** action is destructive and deletes old generations before switching.

The NixOS module also adds a polkit rule that lets members of the `wheel` group reboot and power off without a password prompt (`org.freedesktop.login1.reboot`, `reboot-multiple-sessions`, `power-off`, and `power-off-multiple-sessions`). Installing the module therefore changes power-operation authentication as well as update UI behavior.

The flake URI, clone path, branch name, and system name are interpolated into shell commands with single-quote escaping. A `git+` URL is fetched as the user before `sudo`; the rebuild then runs against the local clone, so root never needs the user's git credentials.

## Limits

- The tool compares system derivation store paths only. It does not list package versions, inspect individual package updates, or report what changed between generations.
- Checks depend on a successful flake evaluation and network or cache access for the configured URI; evaluation is capped at 300 seconds. Errors are stored in `last_error` and shown in the GUI.
- The module runs the daemon as a user service. It does not run before the user logs in or as root, so checks do not continue when no user session exists. The daemon and tray are separate user units; the tray unit needs a StatusNotifierItem host in the desktop session.
- The GUI does not perform its own check when the daemon is unreachable. Rebuild buttons require an available update from the daemon. The README statement that the daemon runs as root on the system bus is outdated relative to the module and docs.
- A logical update comparison does not guarantee a successful build or boot. Rebuilds are launched in the embedded terminal without a rollback step. The clean-store action deletes generations older than 30 days and is not undoable.
- The module's polkit rule allows passwordless reboot and power-off for the `wheel` group.

## Sources

- [simple-nix-update-gui README](https://github.com/ojuny-project/simple-nix-update-gui/blob/main/README.md)
- [Configuration reference](https://github.com/ojuny-project/simple-nix-update-gui/blob/main/docs/configuration.md)
- [Generated options reference](https://github.com/ojuny-project/simple-nix-update-gui/blob/main/OPTIONS.md)
- [NixOS module and user units](https://github.com/ojuny-project/simple-nix-update-gui/blob/main/modules/nixos.nix)
- [Daemon D-Bus interface and evaluation](https://github.com/ojuny-project/simple-nix-update-gui/blob/main/daemon/src/main.rs)
- [GUI polling, rebuild commands, and cleaning](https://github.com/ojuny-project/simple-nix-update-gui/blob/main/gui/src/main.rs)
- [Template Updates page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/02-core/10-updates.nix)
