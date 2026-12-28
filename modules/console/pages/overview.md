# Console template

> Status: implemented template modules and setup/check apps, but not hardware-tested. The repository defines static, module-tree, patch-shape, casting and console-config checks, including a casting VM test. No recorded hardware install or first boot exists, and no version is tagged.

## What this covers

The `ojuny-console-template` living-room console: its purpose, requirements, layout, installation through the setup and check apps, the always-enabled console session, auto-login, default management services, the settings-page map, documentation and limits. [Controllers and Steam](controllers-and-steam.md) covers controllers, display, upscaling, compatibility, capture, applications and casting. [Anti-cheat](anti-cheat.md) covers EAC and BattlEye preparation. [Console management](management.md) covers the web GUI, device management and rebuilds. [Console first boot](first-boot.md) covers the first power-on journey.

## Purpose

The console edition behaves like a console rather than a desktop with Steam added. It boots into a gamescope Steam Big Picture session, logs in automatically, and uses the `ojuny-console-desktop` layer for the session and greeter. It targets a TV, a controller and one local account.

- The console session is always enabled and is the default session.
- There is no desktop session and no console-session off switch.
- `nix-web-gui` is the settings surface and is enabled by default.
- `nix-connect` is enabled by default for LAN discovery and management.
- `nix-settings-gui` is not part of this template.
- Steam is installed from nixpkgs; unfree packages are allowed on the Nix settings page. No Steam account is stored in the repository.

## Requirements

- `x86_64-linux`.
- NixOS with the `nix-command` and `flakes` experimental features enabled.
- `git` on `PATH`.
- A Steam account.
- A GPU and display that Steam and gamescope support.
- A wired network connection for the first boot, since the unattended and minimal installer paths do not configure Wi-Fi.

## Layout

The flake uses `flake-parts` plus `import-tree ./modules` and declares only `x86_64-linux`.

| Path | Contents |
| --- | --- |
| `modules/01-users` | Console account and home-manager block. |
| `modules/02-core` | Display, input, controllers, theme, typography, Git, startup, Nix settings, audio and upscaling. |
| `modules/03-steam` | Console session page, compatibility, capture and anti-cheat. |
| `modules/04-applications` | Installed application base list, web apps, non-Steam apps, phone connect and casting receiver. |
| `modules/05-system` | Hardware, host, imports, configuration, Secure Boot, Bluetooth, networking, graphics, power, Plymouth, facter and mounts. |
| `modules/backend` | Session, theme, controller, Steam, application, audio and system backends. |
| `modules/flake` | Check and package outputs. |
| `modules/patches` | Automatic patch gate and stubs. |
| `packages` | Console helper packages for cast receivers, cover art, gamepad desktop input, Flatpak shortcuts and mounts. |
| `scripts` | Setup, generators, hardware regeneration and check scripts. |
| `docs` | Console journey, sessions, anti-cheat, management and generated module tree. |
| `tests` | Patch-shape check. |

The flake imports `ojuny-console-desktop` for the `desktop.ojuny.console.*` options and session package. It re-exports `nixosModules.default` and `homeManagerModules.default` from that input.

## Install and check

Fork the repository, then run the setup app from the fork or from the upstream flake. Check a fork before installing:

```sh
nix run .#check
nix run .#check -- --system
```

`nix run .#check` validates the required files (`flake.nix`, `scripts/setup.sh`, `scripts/generate-hw.sh`, `scripts/generate-user.sh`, `scripts/create-new-system.sh` and `scripts/flake_structure.py`), the required module declarations (`host-imports`, `system-configuration`, `system-hardware`, `system-bootloader` and `users`), at least one `nixosConfigurations` host, and that annotated page option values are bare attributes rather than wrapper expressions. `--system` also evaluates the system toplevel and requires generated hardware. `--static` skips Nix evaluation. The flake's static `checks.template` runs the same checker with `--static`.

The setup app follows the template flow:

1. Fork the repository and enter the git URL of your fork.
2. Optionally pick a branch. The script lists fork branches, accepts a typed name, and validates a non-empty name with `git check-ref-format --branch`; an invalid branch exits 2. Pass `--branch`/`-b` or set `OJUNY_BRANCH` to skip the prompt. An unreachable fork leaves the branch list empty without failing.
3. Choose a clone location, defaulting to `~/repos/nix-flake` or `OJUNY_CLONE_DIR`. An existing path stops the script.
4. On an existing Ojuny or NixOS install, read the previous `system.stateVersion` from the running Ojuny flake source or `/etc/nixos/configuration.nix`; default to `26.11` on a fresh system.
5. Run `generate-hw`, `generate-user` and `create-new-system`. `generate-hw` writes the hardware, bootloader and optional `facter.json` report; `generate-user` writes the account module with a hashed password; `create-new-system` writes hostname and host wiring with a hostname prompt defaulting to the current host name.
6. Run `git add -A`.
7. Offer a boot-mode rebuild and an optional reboot. The Console setup has no desktop pre-build target list. On an installed system use:

```sh
sudo ojuny rebuild          # build and switch the running system
sudo ojuny rebuild boot     # make the new generation the boot default
```

The generated files use the standard module names: `system-hardware` and `system-bootloader` in `modules/05-system/00-hardware.nix`, `users` in `modules/01-users/01-user.nix`, and the host in `modules/05-system/00-host.nix` with hostname and repository path in `modules/05-system/01-configuration.nix`. The account generator defaults to the `networkmanager`, `wheel`, `video` and `input` groups and a login shell prompt where empty uses the system default; it hashes the password with `mkpasswd` and records `ojuny.primaryUser`.

The setup source contains a test-only branch for the username `den` that moves the temporary `_00-ssh-test.nix` module and imports a test SSH module. Do not use that name for a real account.

## Session and defaults

The console layer registers one session package at `/run/current-system/sw/share/wayland-sessions/ojuny-console.desktop`, with session id `ojuny-console` and `providedSessions = [ "ojuny-console" ]`. Its executable starts:

```text
gamescope --steam -f <display flags> -- steam -steamos -pipewire-dmabuf -gamepadui
```

Display flags come from the Display and Upscaling pages, and input flags from the Input page. `forceWindowsFullscreen` is on by default, and Chromium web apps also start with `--start-fullscreen`. `services.displayManager.defaultSession` is set to `ojuny-console`.

The Console page controls auto-login and the recovery command. Auto-login is on by default and logs the primary account into the console session without the greeter; an empty account field uses `ojuny.primaryUser`. Disabling auto-login leaves the Dux greeter, where the console session is selectable. When gamescope or Steam exits with status 0, the session ends and the display manager returns. A non-zero exit runs the configured recovery command, or returns to the greeter when the command is empty. There is no desktop target; `programs.steam.gamescopeSession` is refused by an assertion because it writes `steam.desktop` and claims the `steam` session id.

`nix-web-gui` is enabled by default on port 8787 on all interfaces with its firewall port open and PAM authentication restricted to `wheel` by default. `nix-connect` is enabled by default for LAN discovery and management. See [Console management](management.md).

## Settings pages

Categories and pages come from the `@menu` headers in `modules/`. The template has no settings page for turning the console session off.

| Category | Pages |
| --- | --- |
| `01-Users` | Users: console account and home-manager settings. |
| `02-Core` | Display, Upscaling, Input, Controllers, Theme, Typography, Git, Startup, Nix settings and Audio. |
| `03-Steam` | Console (auto-login and recovery command), Compatibility, Capture and Anti-cheat. |
| `04-Applications` | Installed applications, Web apps, Non-Steam apps, Phone connect and Casting receiver. |
| `05-System` | System, Networking, Bluetooth, Graphics, Hardware profile, Power, Mounts and hidden Plymouth. |

Theme defaults to palette `nova`, dark polarity and a palette-recolored wallpaper preset. Audio uses PipeWire with ALSA and PulseAudio compatibility, a 48000 Hz clock, 1024-frame quantum and JACK compatibility off. System configuration owns the kernel selector, hostname, time zone, locale, console keymap, patches switch, package source, zswap and boot generation limit.

## Documentation map

- `docs/console.md`: console user journey, controller and phone pairing, Steam sign-in, casting, auto-login interaction with LUKS and the keyring, and recovery.
- `docs/sessions.md`: session id and desktop entry, launch path, default session, greeter, auto-login and recovery.
- `docs/anti-cheat.md`: EAC and BattlEye runtime preparation, EACv2 boot mode, requirements, setup, diagnostics and limits.
- `docs/management.md`: nix-web-gui defaults, allowed groups, nix-connect, LAN cache and security limits.
- `docs/module-tree.md`: generated list of every module file.
- `README.md` and `DRAFT.md`: requirements, implemented behavior and draft scope, including open questions.

## Limits

- `x86_64-linux` only. The flake declares no other system.
- No hardware install or hardware test is recorded. The flake is not hardware-tested and no version is tagged; pin a commit.
- Steam is required for the primary experience. No DRM circumvention and no game compatibility guarantee; Proton results vary by title.
- There is no desktop session and no multi-user console mode. The template targets one local console account.
- The repository stores no Steam account and does not provision gaming accounts.
- Auto-login does not unlock a LUKS volume or guarantee an unlocked keyring; the boot passphrase or key file is still required at boot, and Steam may ask for a password on first use after a reboot.
- HDR, VRR and frame pacing depend on the GPU, kernel, Mesa and display. Miracast needs a Wi-Fi Direct capable adapter and an interface setting.
- The console has no on-screen text-field keyboard beyond Steam's on-screen keyboard and controller binds. Entering text in a browser settings page needs a keyboard from the controller or another device.
- KDE Connect remote input uses gamescope's Xwayland display; native Wayland applications outside it are not covered.
- Cast receivers cover AirPlay, Android YouTube DIAL and Lounge, Spotify Connect, AirPlay audio and Miracast. Certified Google Cast receivers and DRM content are not supported.
- The setup app's offered rebuild performs a boot-mode build itself; later changes should use `sudo ojuny rebuild` or `sudo ojuny rebuild boot` through the `ojuny` CLI.
- The setup source's `den` username branch is for test rigs only; do not use it for a real console account.

## Sources

- [ojuny-console-template README](https://github.com/ojuny-project/ojuny-console-template#readme)
- [ojuny-console-template DRAFT](https://github.com/ojuny-project/ojuny-console-template/blob/main/DRAFT.md)
- [Console user journey](https://github.com/ojuny-project/ojuny-console-template/blob/main/docs/console.md)
- [Sessions](https://github.com/ojuny-project/ojuny-console-template/blob/main/docs/sessions.md)
- [Remote management](https://github.com/ojuny-project/ojuny-console-template/blob/main/docs/management.md)
- [Setup script](https://github.com/ojuny-project/ojuny-console-template/blob/main/scripts/setup.sh)
- [Template check](https://github.com/ojuny-project/ojuny-console-template/blob/main/scripts/check-template.py)
- [Flake outputs and checks](https://github.com/ojuny-project/ojuny-console-template/tree/main/modules/flake)
- [Module tree](https://github.com/ojuny-project/ojuny-console-template/blob/main/docs/module-tree.md)
