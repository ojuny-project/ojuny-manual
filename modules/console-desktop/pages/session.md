# Console desktop session

> Status: implemented, not hardware-tested. Flake evaluation passes. The VM test is available as a package and is not part of `nix flake check`.

## What this covers

The `ojuny-console-desktop` layer for Ojuny Console: the Gamescope Steam Big Picture session, its session id and launch path, the dux greeter and auto-login, the Steam shortcut writer, what Nix and Steam each own, and recovery when the session exits. It does not cover the console template's settings pages, anti-cheat boot mode, casting receivers or application catalog, which live in the template.

## What the layer installs

- `ojuny-console.desktop`, with session id `ojuny-console`. The standard `steam.desktop` is never written, replaced or claimed.
- A Gamescope wrapper running Steam with the default arguments `-steamos -pipewire-dmabuf -gamepadui`.
- The dux greeter with sway, enabled on NixOS when the console layer is enabled.
- `ojuny-console-shortcut`, the non-Steam shortcut reconciler used by the template for applications and web apps.

The template's console settings frontend was removed. `nix-web-gui` is the settings surface used by the console template. This layer exports a NixOS module, a Home Manager module and standalone packages.

## Requirements

- NixOS or Home Manager with flakes enabled.
- Steam from nixpkgs, with unfree packages allowed.
- Gamescope and a Wayland display manager.
- A Steam account. The repository does not store one.
- For local evaluation, `nix run github:ojuny-project/ojuny-console-desktop`. The runner uses temporary `XDG_CONFIG_HOME`, `XDG_STATE_HOME`, `XDG_CACHE_HOME` and `XDG_DATA_HOME` directories, falls back to the bundled Mesa drivers when `/run/opengl-driver` is absent, and runs the session under `dbus-run-session`.

Installation on a machine goes through the Ojuny console template. Rebuilds use `sudo ojuny rebuild`, or `sudo ojuny rebuild boot` where a boot-mode activation is needed.

## Session id and launch path

The NixOS module registers one session package through `services.displayManager.sessionPackages`:

```text
/run/current-system/sw/share/wayland-sessions/ojuny-console.desktop
```

The desktop file carries `providedSessions = [ "ojuny-console" ]`. Its Exec line runs `ojuny-console-session`, which starts:

```text
gamescope --steam -f <display and input flags> -- steam -steamos -pipewire-dmabuf -gamepadui
```

The default Steam arguments can be changed with `session.steamArgs`, and `steam.extraArgs` appends to them. Display flags come from `desktop.ojuny.console.display.*` and input flags from `desktop.ojuny.console.input.*`. `display.forceWindowsFullscreen` defaults to true, so web apps and external applications fill the output without their own fullscreen switch. `session.extraGamescopeArgs` remains the raw fallback for Gamescope flags without a typed option.

On x86_64 NixOS, the session wrapper also uses the Steam webhelper shim package built by the repository. The generated command adds `-cef-force-gpu` and `-cef-disable-xcomposite-workaround` and loads the shim through `LD_PRELOAD`.

`services.displayManager.defaultSession` is set to `desktop.ojuny.console.session.name`, which defaults to `ojuny-console`. The module adds assertions that refuse `programs.steam.gamescopeSession` because that option writes `steam.desktop` and claims the `steam` session id, refuse a session name of `steam`, and require `autoLogin.user` whenever auto-login is enabled. The fix for a refused Gamescope session is to disable `programs.steam.gamescopeSession`.

The Home Manager module copies the session file into `~/.local/share/wayland-sessions`. GDM and LightDM do not scan the user profile, so the session file must be linked into `/usr/share/wayland-sessions` or the display manager configured to find it. `autoLogin`, `power`, the greeter, `steam.extraCompatPackages`, `input.steamHardware`, `input.extraUdevRules` and `input.extest` are NixOS-only.

## Greeter and auto-login

On NixOS the layer enables the dux greeter with the sway compositor when the console layer is enabled. `desktop.ojuny.console.autoLogin.enable` and `autoLogin.user` set `services.displayManager.autoLogin`. Auto-login is off by default, and the draft requirement is that the user is set explicitly when it is turned on. With auto-login disabled, the greeter lists the console session.

Auto-login logs the account in without the greeter. It does not unlock a LUKS volume, so the disk password or a key file is still required at boot. If the keyring is locked, Steam may ask for a password on first use after a reboot.

The console template always enables the session and has no session off switch. Its Console page controls auto-login and the recovery command. Disabling auto-login leaves the dux greeter. There is no desktop target session in the template.

## Exit and recovery

When Steam exits with status 0, or Gamescope exits with status 0, the wrapper exits and the display manager returns. When Gamescope or Steam exits non-zero, the wrapper runs `session.recoveryCommand` if it is set, then exits with the original status.

A useful recovery command switches to a desktop target when one is installed:

```nix
desktop.ojuny.console.session.recoveryCommand = "systemctl --user start graphical-session.target";
```

The exact command depends on how the desktop target is registered. The console template has no desktop target session; leaving the command empty returns to the greeter.

A failed console session with auto-login enabled can loop through the greeter and straight back into the failing session. Disable auto-login while debugging:

```nix
desktop.ojuny.console.autoLogin.enable = false;
```

## Steam state ownership

Nix owns the session definition and the shortcut definition. Steam owns the account, the game library, Steam Input controller layouts and the userdata directory. The boundary is explicit:

| Path | Owner | Policy |
| --- | --- | --- |
| `~/.local/share/Steam/userdata/<id>/config/shortcuts.vdf` | Steam and Nix | Entries are added or updated while Steam is stopped, with a file lock and atomic replacement |
| Steam logs and other state under the user's home | Steam | Not managed |

The shortcut reconciler `ojuny-console-shortcut` finds numeric Steam userdata directories, parses each `shortcuts.vdf` as binary VDF, matches an entry by app name or app id, updates it or appends one entry, and writes a temporary file before replacing the original. The app id is the CRC32 of the executable and name with the high bit set. It refuses to write while a process named `steam` is running. Its user service runs at `default.target` before `graphical-session.target`, which is also before Steam starts in the normal path. `--remove` deletes only the entry this repository owns.

The repository never stores a Steam account. The first launch asks for a login, and the reconciler skips systems with no userdata directory and runs again on the next login.

## Manual checks

From a TTY or another session:

```sh
systemctl --user status ojuny-console-shortcut
journalctl --user -u ojuny-console-shortcut -b
```

Steam's own log is under `~/.steam/steam/logs/`.

The repository checks are:

```sh
nix flake check
nix build .#test-vm-session
```

The flake check covers evaluation, the session desktop file and the shortcut writer. `test-vm-session` builds a NixOS VM and checks that `ojuny-console.desktop` exists and `steam.desktop` does not. The VM test is not part of the default check.

## Limits

- The layer is not hardware-tested, and no end-to-end install is recorded.
- The gaming session depends on Steam, Gamescope and a working GPU driver. There is no game compatibility guarantee and no VRAM or performance measurement.
- HDR, VRR, tone mapping and gamut depend on the GPU, kernel, Mesa and display.
- The repository stores no Steam account and does not manage Steam Input controller layouts.
- Text fields need a keyboard; use Steam+X for the on-screen keyboard.
- The layer provides no desktop environment of its own and no remote management service. Those belong to the template.
- No handheld or console hardware certification is claimed.

## Related pages

- [Console desktop options](options.md)

## Sources

- [ojuny-console-desktop README](https://github.com/ojuny-project/ojuny-console-desktop#readme)
- [Sessions](https://github.com/ojuny-project/ojuny-console-desktop/blob/main/docs/sessions.md)
- [Recovery](https://github.com/ojuny-project/ojuny-console-desktop/blob/main/docs/recovery.md)
- [Steam state](https://github.com/ojuny-project/ojuny-console-desktop/blob/main/docs/steam-state.md)
- [Console template README](https://github.com/ojuny-project/ojuny-console-template#readme)
- [Console template sessions](https://github.com/ojuny-project/ojuny-console-template/blob/main/docs/sessions.md)
