# Settings pages

> Status: the page taxonomy and annotations are implemented in the template modules. The scanner rules are documented, but no first boot or full GUI review is recorded in the repository.

## What this covers

The category and page map from `docs/02-settings-menu.md`: the template page files, their categories, template-specific defaults and pointers to the modules that own page behavior. It is a map of the settings surface, not a per-option reference. [First boot](first-boot.md) covers the first-boot sequence.

## Menu formation and annotations

The scanner, annotation markers, widget types, visibility, category sorting,
page ordering and module shape rules are on the `Menu and option annotations`
page in the `settings-menu` module. The window, search, filtering, save flow and
rebuild behavior are on the `Settings menu` page in the `settings-menu` module.

In the mainline template, the menu categories are `01-Users` through `07-System`,
followed by the unprefixed `Patches` category. Files without a menu include
`03-desktop/00-mango.nix` (the MangoWM and Dux session switch and portals), the
generated `system-hardware` and `system-bootloader` modules, `00-host.nix`,
`00-imports.nix`, `07-system/_00-ssh-test.nix` (temporary test module), the
generated `system-hardware-quirks` module and backend helpers.

## 01-Users

| Page (file) | Template note |
| --- | --- |
| Users (`01-user.nix`) | Account page generated from the template seed; behavior on `Users and accounts` in `users`. |
| Common settings (`02-commonsettings.nix`) | Sets `users.mutableUsers = false`; behavior on `Users and accounts` in `users`. |

## 02-Core

| Page (file) | Template note |
| --- | --- |
| Display (`01-display.nix`) | Monitor editor; see `Configuration` in `ojuny-desktop`. |
| Audio (`12-audio.nix`) | See the `Audio` page in `audio`. |
| Input (`02-input.nix`) | Keyboard, pointer, touch, tablet and Fcitx5 controls; see `Configuration` in `ojuny-desktop`. |
| Keybinds (`03-binds.nix`) | See the `Keybinds` page in `ojuny-desktop`. |
| Gestures (`04-gestures.nix`) | Touchpad gesture controls; see `Configuration` in `ojuny-desktop`. |
| Theme (`05-theme.nix`) | Default palette is `everforest-dark-hard`, pinned by the Stylix and settings-GUI inputs; see `Configuration` in `ojuny-desktop`. |
| Typography (`05-typography.nix`) | Default monospace family is `CaskaydiaCove Nerd Font Mono`; sans and serif use `CaskaydiaCove Nerd Font`; see `Configuration` in `ojuny-desktop`. |
| Compositor looks (`05-compositor.nix`) | See `Configuration` in `ojuny-desktop`. |
| Shell looks (`05-shell.nix`) | See `Surfaces` in `ojuny-desktop`. |
| Browser (`06-browser.nix`) | Firefox, Chrome or Brave selection with browser profiles and MIME defaults; see `Components and troubleshooting` in `ojuny-desktop`. |
| Git (`07-git.nix`) | Git identity, line endings and credential helper controls. |
| Terminal (`08-terminal.nix`) | Template terminal and shell defaults are on [Mainline template](overview.md); see `Components and troubleshooting` in `ojuny-desktop` for the Ghostty wrapper. |
| Startup (`09-autostart.nix`) | Login commands, reload commands, sourced files and session environment. |
| Updates (`10-updates.nix`, hidden) | Hidden page for update tooling, the disabled Dux updater and settings-GUI integration defaults; see `Updates and rollback` in `updates`. |
| Nix settings (`11-nixsettings.nix`) | See the `Nix settings` page in `core`. |

## 03-Desktop

The desktop page behavior is owned by `ojuny-desktop`; `00-mango.nix` is the under-the-hood session switch that enables the desktop layer.

| Page (file) | Template note |
| --- | --- |
| Under-the-hood Mango (`00-mango.nix`, no menu) | Enables the MangoWM and Dux Modular Shell session (`desktop.ojuny.enable`) and adds the Ojuny remote desktop portal. |
| Login (`01-login.nix`, hidden) | Greeter (`programs.dms-greeter`) with sway compositor and hidden advanced controls; see `The session` in `ojuny-desktop`. The greeter is intentionally not systemd-sandboxed because the user session inherits its sandbox. |
| Window management (`02-mangosettings.nix`) | See `Windows and workspaces` in `ojuny-desktop`. |
| Master layout (`03-mangomaster.nix`) | See `Windows and workspaces` in `ojuny-desktop`. |
| Dwindle layout (`04-mangodwindle.nix`) | See `Windows and workspaces` in `ojuny-desktop`. |
| Monocle and deck (`13-monocle-deck.nix`) | See `Windows and workspaces` in `ojuny-desktop`. |
| Scroller layout (`05-scroller.nix`) | See `Windows and workspaces` in `ojuny-desktop`. |
| Workspaces (`06-mangoworkspaces.nix`) | See `Windows and workspaces` in `ojuny-desktop`. |
| Overview (`06-overview.nix`) | See `Windows and workspaces` in `ojuny-desktop`. |
| Notifications (`07-notifications.nix`) | See `Components and troubleshooting` in `ojuny-desktop`. |
| Clipboard (`08-clipboard.nix`) | See `Surfaces` and `Components and troubleshooting` in `ojuny-desktop`. |
| On-screen display (`09-osd.nix`) | See `Surfaces` in `ojuny-desktop`. |
| Sounds (`10-sounds.nix`) | See `Audio` in `audio` and `Surfaces` in `ojuny-desktop`. |
| Screensaver (`11-screensaver.nix`) | See `The session` in `ojuny-desktop`. |
| Night light (`12-nightlight.nix`) | See `Components and troubleshooting` in `ojuny-desktop`. |

## 04-GUI

The bar, dock, launcher, dashboard, control center, menu and dot pages belong to the Dux surface layer. The template keeps the Bar preset dropdown, the custom bar editor and the widget catalog; preset definitions live in `ojuny-desktop`.

| Page (file) | Template note |
| --- | --- |
| Bar (`01-bar.nix`) | Bar preset dropdown, custom bar editor and `@widget-preset` catalog; see `Surfaces` in `ojuny-desktop`. |
| Dock (`02-dock.nix`) | Dock is off by default; see `Surfaces` in `ojuny-desktop`. |
| Launcher (`03-launcher.nix`) | See `Surfaces` in `ojuny-desktop`. |
| Dashboard (`04-dashboard.nix`) | Default sysmon card; sysmon metrics are edited in the card editor; see `Surfaces` in `ojuny-desktop`. |
| Control center (`05-controlcenter.nix`) | See `Surfaces` in `ojuny-desktop`. |
| Ojuny menu (`06-menu.nix`) | Nix-managed application menu tree; merges `extraEntries` at build time; see `Configuration` in `ojuny-desktop`. |
| Dot and floating island (`07-dot.nix`) | Optional standalone surfaces, both off by default; see `Surfaces` in `ojuny-desktop`. |

## 05-Applications

| Page (file) | Template note |
| --- | --- |
| Installed applications (`01-applist.nix`) | Base packages and default file manager (`dux-files` as `dfiles`); see `Components and troubleshooting` in `ojuny-desktop`. |
| Multimedia (`02-multimedia.nix`) | Media player, image viewer, OBS, Audacity, GIMP, creative tools and calculator selection. |
| Office (`03-office.nix`) | LibreOffice, document MIME defaults, ArtCraft apps and notes tools. |
| Vesktop (`04-vesktop.nix`) | Discord client install, autostart and per-user settings. |
| Gaming (`05-steam.nix`) | Steam is off by default; see `Components and troubleshooting` in `ojuny-desktop`. |
| KDE Connect (`06-kdeconnect.nix`, hidden) | Hidden page with no switch of its own; follows the DMS KDE Connect plugin; see `Components and troubleshooting` in `ojuny-desktop`. |
| Screenshots (`07-screenshot.nix`) | Screenshot capture, annotation, OCR and keybinds in the always-active common mode. |
| App format compatibility (`08-appimage.nix`) | AppImage runtime and Windows application engine selector (`none`, `wine`, `raven`); see the `Raven` page in `raven`. |

## 06-Utility

The utility pages wire the template's desktop components and policy merges; see `Components and troubleshooting` in `ojuny-desktop`.

| Page (file) | Template note |
| --- | --- |
| File search (`00-dsearch.nix`) | dsearch file indexer service and policy. |
| Files (`01-dux-files.nix`) | Dux Files policy keys merged into `~/.config/dfiles/ui-settings.json`. |
| Calendar (`02-dux-calendar.nix`) | Dux Calendar policy keys merged into `~/.config/dankcal/ui-settings.json`. |
| System monitor (`03-dgop.nix`) | Optional dgop HTTP API, disabled by default. |
| Edit (`04-dux-edit.nix`) | Dux Edit defaults, enabled by default and set as default graphical text editor. |
| Web apps (`05-webapps.nix`) | Chromium-based web application desktop entries keyed by id. |
| DMS plugins (`06-plugins.nix`) | Plugins shipped with the desktop. |

## 07-System

| Page (file) | Template note |
| --- | --- |
| Generated hardware (`00-hardware.nix`, no menu) | Generated module; written by `generate-hw`, do not hand-edit; see `Hardware configuration` in `hardware`. |
| Host and imports (`00-host.nix`, `00-imports.nix`, no menu) | Host registration and the import list; see `Flake module contract` in `core`. |
| Secure Boot (`00-secureboot.nix`) | Optional Lanzaboote flow plus the rEFInd `Other systems` switch (off by default) and the recovery UKI switch (on by default); see `Secure Boot` in `secure-boot`, `Multiboot` in `multiboot` and `Recovery` in `recovery`. |
| System (`01-configuration.nix`) | Kernel, patches switch, repository path, package sources, hostname, time zone, locale, keymap, zswap, transparent huge pages and boot generation limit. `system.stateVersion` is present but not annotated. See `System configuration` and `Nix settings` in `core`, and `Patches` in `patches`. |
| Networking (`02-networking.nix`) | See the `Networking` page in `networking`. |
| Bluetooth (`03-bluetooth.nix`) | Bluetooth enable, power-on-at-boot, experimental features, Blueman and media controls. |
| Graphics (`04-graphics.nix`) | See the `Graphics` page in `graphics` and `Hardware configuration` in `hardware`. |
| Hardware profile (`09-facter.nix`) | Read-only detection plus profile dropdown; see `Hardware configuration` in `hardware`. |
| Power (`05-power.nix`) | Charge limit, battery alerts, power profiles, lid policy, stay-awake, idle and lock timeouts, suspend and power menu actions. |
| Lock screen (`06-lock.nix`) | Lock behaviour, fingerprint and security-key authentication, lock widgets, display colours and video screensaver. |
| Plymouth (`07-plymouth.nix`, hidden) | Hidden Stylix-coloured Plymouth boot splash with the Ojuny logo and greeter handoff. |
| Accessibility (`08-accessibility.nix`) | Orca, BRLTTY, high-contrast palette, ICC profile, mono audio, reduced motion, wvkbd and accessibility keybinds. |
| Mounts (`10-mounts.nix`) | See the `Storage and mounts` page in `storage`. |

## Patches

`Patches` is an unprefixed category that appears after `07-System`. Six patches are pre-included and each has its own page and switch; installed registry patches add one page each. The pre-included files live under `modules/patches`; the patch concept, gate, registry commands and per-patch behavior are on the `Patches` page in `patches`.

## Limits

Settings menu, annotation, scanner and custom-widget limits are documented on the `Settings menu` and `Menu and option annotations` pages in `settings-menu`. Desktop widget and editor limits are on the `Configuration` page in `ojuny-desktop`.

## Sources

- [Settings menu taxonomy](https://github.com/ojuny-project/ojuny-template/blob/main/docs/02-settings-menu.md)
- [Settings GUI limitations](https://github.com/ojuny-project/ojuny-template/blob/main/docs/05-settings-gui-limitations.md)
- [Architecture and module shape](https://github.com/ojuny-project/ojuny-template/blob/main/docs/01-architecture.md)
- [Module tree](https://github.com/ojuny-project/ojuny-template/blob/main/docs/module-tree.md)
- [Hardware matrix](https://github.com/ojuny-project/ojuny-template/blob/main/docs/hardware-matrix.md)
- [External media](https://github.com/ojuny-project/ojuny-template/blob/main/docs/13-external-media.md)
- [ojuny-patches registry](https://github.com/ojuny-project/ojuny-patches)
