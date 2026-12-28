# The session

> Status: implemented in source, untested end to end. Describes `ojuny-desktop` at commit `34462aa` and the matching `ojuny-template` desktop modules. No release tag exists and no full session has been recorded as tested.

## What this covers

What starts when you log in to Ojuny Desktop, how the session is registered and launched, what the greeter and splash do, and how to try the session without installing it. Surfaces, window management, keybinds and configuration are on the other pages of this module.

## Session shape

Ojuny Desktop is one Wayland session built from MangoWM and Dux Modular Shell. MangoWM is the compositor; Dux Modular Shell runs on top and supplies the bar, launcher, notifications, lock screen and the rest of the shell. An X11 session does not work.

The session is registered as `Ojuny Desktop` with id `ojuny`. The template module sets `services.displayManager.defaultSession = "ojuny"` and enables the graphical greeter through `dux-greeter` with the sway compositor. The generated Dux settings and session documents are passed to the greeter as `settings.json` and `session.json`, so the login screen uses the same configured appearance and session state as the desktop.

The template provides a Login page for the greeter and display manager. It is hidden by default in the menu, and the greeter options cover remembering the last session and user, PAM management, fingerprint and security-key login, and the greeter widget layout. Greeter widget layout and mirroring the lock screen require a save and rebuild.

## Requirements

- Nix with flakes enabled.
- NixOS with the module, or Home Manager on an existing system.
- A Wayland session. MangoWM is the compositor, so X11 cannot host it.
- Dux Modular Shell and Dux Edit use the separately packaged `dux-qt-runtime` dependency supplied through their own flake inputs.
- Stylix is optional. Import the Stylix module before enabling `desktop.ojuny.stylix.enable`; the template enables it from the Theme page.
- Disk and memory use have not been measured.

## Installation and first run

Installation goes through the Ojuny template. Import the desktop module in the template's host configuration, enable `desktop.ojuny.enable`, then apply with:

```sh
sudo ojuny rebuild
```

Use `sudo ojuny rebuild boot` when the new generation should become the boot default instead of switching the running system. Activation writes the generated links and starts the user services; restarting the shell is described in [Configuration](configuration.md).

To try the nested session without installing anything:

```sh
nix run github:ojuny-project/ojuny-desktop
```

The runner uses temporary `XDG_CONFIG_HOME`, `XDG_STATE_HOME`, `XDG_CACHE_HOME` and `XDG_DATA_HOME` directories. It invokes the same `ojuny-config` linker with the default configuration, enables the shared plugin set, places the generated Ghostty config in the temporary config home, and runs the wrapped session under `dbus-run-session`. The temporary directories disappear when the session exits, and the runner does not touch an installed Dux configuration.

For a one-off package command, the repository also exposes the wrapped packages and applications through its flake. The nested runner is the default package. There is no tagged release; pin a commit when using the flake directly.

## Launch flow

MangoWM is launched with `-c` against `~/.config/mango/ojuny.toml`, a stable symlink into the Nix store. The Mango wrapper first calls `ojuny-config --links-only` to refresh the generated links, then starts the compositor with that file. The link sits beside any user-owned `config.toml` or `config.conf`; Mango's watcher matches exact paths, so only `ojuny.toml` triggers a reload.

The generated Mango `exec_once` list starts the session components once. The defaults are:

- `dms run`, the wrapped Dux Modular Shell.
- `wl-clip-persist --clipboard regular`, the clipboard owner.
- `wl-paste --type text --watch cliphist store` and `wl-paste --type image --watch cliphist store`, the clipboard history writers.
- `ojuny-ghostty`, the Ghostty wrapper used by terminal binds.
- `ydotoold`, the synthetic input daemon.

The template's Startup page keeps those entries and adds `dcal run -d --hidden` for Dux Calendar. It also exposes extra login commands, commands run on every reload (`ojuny-splash-quit` by default) and extra Mango source files.

The Dux wrapper seeds the writable session file in `~/.local/state/dms`, supplies the runtime `PATH` for the shell and its dependencies, and starts the shell on `dms run`. The Dux Modular Shell wrapper is installed as `dms`.

## Greeter, login and splash

The greeter is `dux-greeter` running on sway. It reads generated `settings.json` and `session.json` from the store. The template exposes greeter behaviour including auto-login (hidden by default), following lock screen widgets, remembering the last session and user, external PAM management, fingerprint login and U2F security-key login. The lock screen page separately controls fingerprint and security-key authentication for login and unlock.

The login splash is `ojuny-login-splash`. It runs as a user service on `mango-session.target`, after `graphical-session-pre.target` and before `xdg-desktop-autostart.target`, with `PartOf` and `WantedBy` set to `mango-session.target`. It creates one overlay layer surface per output with namespace `ojuny-login-splash` and exclusive keyboard focus. The default Mango layer rule for that namespace disables animation, blur and shadow.

The splash uses a pre-rendered logo, the text "Welcome to Ojuny" and one randomly chosen tip. Assets are generated at build time, so there is no image decoder or font stack at runtime. The first frame uses `wl_shm`; EGL and GLES2 then add the 60-degree rotation animation, and without EGL the static frame remains. It exits on the timer budget, on Escape, or on `--quit`. `desktop.ojuny.splash.*` controls whether it is enabled, the fallback timeout (60 seconds by default), fade-in and fade-out durations (0.3 seconds each), tips and the rebuild behaviour. The template's Login group on the Window management page exposes the same values.

The splash service uses the same runtime directory for IPC, so `--quit` and `ojuny-splash-quit` only reach a splash started in that user session. `desktop.ojuny.splash.showOnRebuild` is described as a legacy compatibility switch; `ojuny rebuild` starts the splash after activation and stops it after the environment reload so build output stays visible.

## Verify

```sh
ojuny dux status
ojuny dux restart
```

`ojuny dux status` runs `dms --version`. Treat it as a version check, not proof that the shell restarted or that a change was loaded. Check that a changed setting appears, or that the shell process is new. If the `ojuny` command is not installed on `PATH`, log out and back in. Restarting the compositor closes every window in the session.

## Limits

- The desktop is one shape: MangoWM with Dux Modular Shell on Wayland. Other desktops exist only as patches or separate templates.
- No end-to-end install or session run is recorded, and performance, disk and memory use are not measured.
- Generated files under `~/.config` are symlinks into the store. Edits there disappear at the next activation.
- Restarting Dux Modular Shell does not reload MangoWM. Loads of the compositor close windows.
- The splash is Wayland-only and needs `zwlr_layer_shell_v1`. Escape only exits if the compositor grants exclusive keyboard focus. The runtime directory must match for `--quit` to work.
- The Home Manager session entry lives at `$profile/share/wayland-sessions/ojuny.desktop`. GDM and LightDM do not scan the user profile, so it must be linked into `/usr/share/wayland-sessions` or the display manager configured.
- The nested runner is for evaluation; it is not a persistent install.

## Sources

- [ojuny-desktop README](https://github.com/ojuny-project/ojuny-desktop#readme)
- [ojuny-desktop design](https://github.com/ojuny-project/ojuny-desktop/blob/main/DESIGN.md)
- [ojuny-login-splash README](https://github.com/ojuny-project/ojuny-login-splash#readme)
- [ojuny-login-splash architecture](https://github.com/ojuny-project/ojuny-login-splash/blob/main/docs/architecture.md)
- [Template login backend](https://github.com/ojuny-project/ojuny-template/blob/main/modules/backend/03-desktop/01-login-backend.nix)
- [Template startup page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/02-core/09-autostart.nix)
