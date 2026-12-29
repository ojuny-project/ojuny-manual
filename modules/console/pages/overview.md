# Console template

> Status: implemented template modules and setup/check apps, but not hardware-tested. The repository defines static, module-tree, patch-shape, casting and console-config checks, including a casting VM test. No recorded hardware install or first boot exists, and no version is tagged.

## What this covers

The `ojuny-console-template` living-room console: its purpose, requirements, layout, template apps and names, settings-page map, template-specific defaults and limits. [Controllers and Steam](controllers-and-steam.md) covers controllers, compatibility, capture, applications and casting. [Anti-cheat](anti-cheat.md) covers EAC and BattlEye preparation. [Console management](management.md) covers the console management defaults and security decisions. [Console first boot](first-boot.md) covers the first power-on journey.

## Purpose

The console edition behaves like a console rather than a desktop with Steam added. It boots into a gamescope Steam Big Picture session, logs in automatically, and uses the `ojuny-console-desktop` layer for the session and greeter. It targets a TV, a controller and one local account.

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

The template exposes the `setup` and `check` apps. Fork the repository and run the Console setup app; the fork, branch, clone, account and rebuild prompts, and the Console-specific setup differences, are described in Setup script install in install.

Check a fork before installing:

```sh
nix run .#check
nix run .#check -- --system
```

`nix run .#check` validates the console repository's required files, module declarations and annotated page option values; `--system` evaluates the system toplevel and requires generated hardware. The Console setup has no desktop pre-build target list.

## Session and defaults

The console session is always enabled and is the default session; there is no desktop session and no console-session off switch. Gamescope launch, session id, greeter and recovery behavior belong to Console desktop session and Console desktop options in console-desktop. Console-specific defaults are auto-login on with an empty account field using `ojuny.primaryUser`; the Console page controls auto-login and the recovery command.

Console management defaults belong to [Console management](management.md).

## Settings pages

Categories and pages come from the `@menu` headers in `modules/`. The template has no settings page for turning the console session off.

| Category | Pages |
| --- | --- |
| `01-Users` | Users: console account and home-manager settings. |
| `02-Core` | Display, Upscaling, Input, Controllers, Theme, Typography, Git, Startup, Nix settings and Audio. |
| `03-Steam` | Console (auto-login and recovery command), Compatibility, Capture and Anti-cheat. |
| `04-Applications` | Installed applications, Web apps, Non-Steam apps, Phone connect and Casting receiver. |
| `05-System` | System, Networking, Bluetooth, Graphics, Hardware profile, Power, Mounts and hidden Plymouth. |

Theme defaults to palette `nova`, dark polarity and a palette-recolored wallpaper preset. Audio settings follow Audio in audio. System configuration owns the kernel selector, hostname, time zone, locale, console keymap, patches switch, package source, zswap and boot generation limit.

## Limits

- `x86_64-linux` only. The flake declares no other system.
- No hardware install or hardware test is recorded. The flake is not hardware-tested and no version is tagged; pin a commit.
- Steam is required for the primary experience, and no DRM circumvention is provided. The repository stores no Steam account and does not provision gaming accounts or games.
- The template targets one local console account and has no multi-user console mode.
- The setup source's `den` username branch is for test rigs only; do not use it for a real console account.

Session, auto-login, display, text-entry and HDR/VRR limits are on Console desktop session in console-desktop. Controller, compatibility, casting and KDE Connect limits are on [Controllers and Steam](controllers-and-steam.md).

## Sources

- [ojuny-console-template README](https://github.com/ojuny-project/ojuny-console-template#readme)
- [ojuny-console-template DRAFT](https://github.com/ojuny-project/ojuny-console-template/blob/main/DRAFT.md)
- [Setup script](https://github.com/ojuny-project/ojuny-console-template/blob/main/scripts/setup.sh)
- [Template check](https://github.com/ojuny-project/ojuny-console-template/blob/main/scripts/check-template.py)
- [Flake outputs and checks](https://github.com/ojuny-project/ojuny-console-template/tree/main/modules/flake)
- [Module tree](https://github.com/ojuny-project/ojuny-console-template/blob/main/docs/module-tree.md)
