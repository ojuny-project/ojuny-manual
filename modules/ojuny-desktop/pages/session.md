# The session

> Status: implemented in source, untested end to end. Describes `ojuny-desktop` at commit `34462aa` and the matching `ojuny-template` desktop modules. No release tag exists and no full session has been recorded as tested.

## What this covers

What starts when you log in to Ojuny Desktop, how the session is registered and launched, how the greeter and splash are wired, and how to try the session without installing it. Surfaces, window management, keybinds and configuration are on the other pages of this module.

## Session shape

Ojuny Desktop is one Wayland session built from MangoWM and Dux Modular Shell. MangoWM is the compositor; Dux Modular Shell runs on top and supplies the bar, launcher, notifications, lock screen and the rest of the shell. An X11 session does not work.

The session is registered as `Ojuny Desktop` with id `ojuny`. The template module sets `services.displayManager.defaultSession = "ojuny"` and enables the graphical greeter through `dux-greeter` with the sway compositor. The generated Dux settings and session documents are passed to the greeter as `settings.json` and `session.json`, so the login screen uses the same configured appearance and session state as the desktop.

The template provides a Login page for the greeter and display manager. It is hidden by default in the menu. The greeter options cover remembering the last session and user, PAM management, fingerprint and security-key login, and the greeter widget layout. Greeter widget layout and mirroring the lock screen require a save and rebuild. The lock screen page separately controls fingerprint and security-key authentication for login and unlock; lock surface defaults are under [Surfaces](surfaces.md).

## Requirements

- Nix with flakes enabled.
- NixOS with the module, or Home Manager on an existing system.
- A Wayland session. MangoWM is the compositor, so X11 cannot host it.
- Stylix is optional; import and enablement requirements are under [Configuration](configuration.md).
- Dux packages and their runtime dependency are described under [Configuration](configuration.md).

## Installation and first run

Installation goes through the Ojuny template. Import the desktop module in the template's host configuration, enable `desktop.ojuny.enable`, then apply with:

```sh
sudo ojuny rebuild
```

See Build and rebuild in the cli module for switch, boot and test modes. Link placement, activation and restarting the shell are described under [Configuration](configuration.md).

To try the nested session without installing anything:

```sh
nix run github:ojuny-project/ojuny-desktop
```

The runner uses temporary `XDG_CONFIG_HOME`, `XDG_STATE_HOME`, `XDG_CACHE_HOME` and `XDG_DATA_HOME` directories. It invokes the same `ojuny-config` linker with the default configuration and runs the wrapped session under `dbus-run-session`. The temporary directories disappear when the session exits, and the runner does not touch an installed Dux configuration.

For a one-off package command, the repository also exposes the wrapped packages and applications through its flake. The nested runner is the default package. There is no tagged release; pin a commit when using the flake directly.

## Launch flow

The session launches MangoWM through the Mango wrapper; wrapper behavior, link placement and watcher behavior are described under [Configuration](configuration.md).

The generated Mango `exec_once` list starts the session components once. The defaults are:

- `dms run`, the wrapped Dux Modular Shell.
- `wl-clip-persist --clipboard regular`, the clipboard owner.
- `wl-paste --type text --watch cliphist store` and `wl-paste --type image --watch cliphist store`, the clipboard history writers.
- `ojuny-ghostty`, the Ghostty wrapper used by terminal binds.
- `ydotoold`, the synthetic input daemon.

The template's Startup page keeps those entries and adds `dcal run -d --hidden` for Dux Calendar. It also exposes extra login commands, commands run on every reload (`ojuny-splash-quit` by default) and extra Mango source files.

The Dux wrapper behind `dms run` is described under [Configuration](configuration.md).

## Splash integration

The login splash is wired through `desktop.ojuny.splash.*` and the template's Login group on the Window management page. Splash flags, defaults, options, service ordering, assets, rendering, quitting behavior and limits are owned by the Ojuny Login Splash page in the ojuny-login-splash module. The desktop layer's default Mango layer rule for the splash namespace is listed under Window rules in [Windows and workspaces](windows-and-workspaces.md).

## Limits

- The desktop is one shape: MangoWM with Dux Modular Shell on Wayland. Other desktops exist only as patches or separate templates.
- No end-to-end install or session run is recorded.
- The nested runner is for evaluation; it is not a persistent install.

## Sources

- [ojuny-desktop README](https://github.com/ojuny-project/ojuny-desktop#readme)
- [ojuny-desktop design](https://github.com/ojuny-project/ojuny-desktop/blob/main/DESIGN.md)
- [ojuny-login-splash README](https://github.com/ojuny-project/ojuny-login-splash#readme)
- [ojuny-login-splash architecture](https://github.com/ojuny-project/ojuny-login-splash/blob/main/docs/architecture.md)
- [Template login backend](https://github.com/ojuny-project/ojuny-template/blob/main/modules/backend/03-desktop/01-login-backend.nix)
- [Template startup page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/02-core/09-autostart.nix)
