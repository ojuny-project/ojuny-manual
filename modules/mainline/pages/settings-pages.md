# Settings pages

> Status: the page taxonomy and annotations are implemented in the template modules. The scanner rules are documented, but no first boot or full GUI review is recorded in the repository.

## What this covers

How `nix-settings-gui` turns module files into settings pages, the category and page taxonomy from `docs/02-settings-menu.md`, and a concise description of what each page controls. It is a map of the settings surface, not a per-option reference. [First boot](first-boot.md) covers opening the settings menu and applying changes.

## How a page becomes a menu

One `.nix` file equals one menu when it has a `@menu` header before its first module assignment. The header sets `displayname`, `icon`, `order`, `description`, `category`, and optionally `systems` and `hidden`. A file without `@menu` is skipped by the scanner and is used for under-the-hood settings.

`@option` comments sit directly above the assignment they describe and set the widget plus metadata such as `label`, `description`, `group`, `order`, `choices`, `min`, `max`, `step`, `unit`, `advanced`, `hidden`, `readonly`, `nullable` and list helpers. Widgets include `switch`, `dropdown`, `radio`, `spin`, `slider`, `text`, `multiline`, `path`, `package`, `packages`, `list`, `color`, `submodule` and `raw`; custom widgets include `bar`, `dock`, `menu`, `monitors`, `plugins`, `keybinds`, `theme`, `facter`, `docker`, `horizontal-submodule`, `table-attrset` and `table-list`.

Category strings are explicit and printed verbatim as section headings. They are sorted as ASCII, so `01-` through `07-` come before `Patches`, and the numeric prefix is shown. Page order within a category is the `@menu order` value. Folder and file numbers do not control GUI order.

Assignments without an `@option` comment are not exposed at the top level. Inside an annotated `submodule` block, unannotated children are still scanned, so a child that must stay out of the GUI needs `hidden = true` (with Advanced off). Generated files, under-the-hood modules and values that must never change carry no menu or no annotation.

Files without a menu include `03-desktop/00-mango.nix` (the MangoWM and Dux session switch and portals), the generated `system-hardware` and `system-bootloader` modules, `00-host.nix`, `00-imports.nix`, `07-system/_00-ssh-test.nix` (temporary test module), the generated `system-hardware-quirks` module and backend helpers.

## 01-Users

| Page | Behavior |
| --- | --- |
| Users (`01-user.nix`) | Accounts widget for `users.users`, with the sibling home-manager block when `homeManager = true`. The setup script seeds one account; more accounts are added in the GUI. The editor default is global, not per-user. |
| Common settings (`02-commonsettings.nix`) | Defaults every account inherits: timestamped home-manager backups, global Home Manager package settings and `users.mutableUsers = false`. |

## 02-Core

| Page | Behavior |
| --- | --- |
| Display (`01-display.nix`) | Monitor layout, position, scale, resolution, refresh rate, transform, VRR, HDR, tearing and HDR depth. The output name is the monitor identity; auto rotation uses an accelerometer and does nothing without one. |
| Audio (`12-audio.nix`) | PipeWire server, sample rate, quantum, JACK compatibility and the freedesktop sound theme used by the Sounds page. |
| Input (`02-input.nix`) | Keyboard repeat and XKB layout, mouse and trackpad behaviour, touch and tablet rules, and Fcitx5 input methods. |
| Keybinds (`03-binds.nix`) | Default, common, group, movement, resize and mouse binds, the snap group and middle-click behaviour. `SUPER+O` toggles the focused display and `SUPER+SHIFT+O` toggles all displays without sleeping them. |
| Gestures (`04-gestures.nix`) | Touchpad swipe and pinch gestures plus swipe tuning thresholds and distances. |
| Theme (`05-theme.nix`) | Base16 palette, dark or light polarity, popup opacity, wallpaper preset or custom image, fill mode, background colour, cycling schedule, transition and random ordering. |
| Typography (`05-typography.nix`) | Font families, script fallbacks, shell text rendering, icon themes and cursor theme and size. The default monospace family is `CaskaydiaCove Nerd Font Mono`; sans and serif use `CaskaydiaCove Nerd Font`. |
| Compositor looks (`05-compositor.nix`) | Gaps, borders, corner radius, Mango blur, shadows, decoration, animations and application theming. |
| Shell looks (`05-shell.nix`) | Dux Modular Shell interface shape and density, surface blur, floating windows, motion, surfaces and colour modes. |
| Browser (`06-browser.nix`) | Default browser, default MIME associations, Firefox and Chromium-family policy, extensions, bookmarks and search engines. |
| Git (`07-git.nix`) | Git identity, branch, line endings, pager, delta display and credential helpers. |
| Terminal (`08-terminal.nix`) | Ghostty, zsh and aliases, safe rm, multiplexer choice, fastfetch logo and terminal tools. Safe rm sends user-session `rm` calls to the trash but does not cover root, services or direct deletion APIs. |
| Startup (`09-autostart.nix`) | Commands run once at login, commands rerun on each reload, extra sourced config files and session environment variables. |
| Updates (`10-updates.nix`, hidden) | Update tooling, the optional repo-sync checker, the disabled Dux updater and the settings-GUI integration defaults. Ojuny does not update on its own. |
| Nix settings (`11-nixsettings.nix`) | Unfree packages, trusted users, experimental features, LAN cache, remote builders, device management, substituters, derived build job and core limits, daemon timeouts, store optimisation, garbage collection and the Nix tool GUIs and cleaner. |

## 03-Desktop

| Page | Behavior |
| --- | --- |
| Under-the-hood Mango (`00-mango.nix`, no menu) | Enables the MangoWM and Dux Modular Shell session (`desktop.ojuny.enable`) and adds the Ojuny remote desktop portal. Every Desktop page takes effect only while this switch is on. |
| Login (`01-login.nix`, hidden) | Greeter (`programs.dms-greeter`) with sway compositor and hidden advanced greeter controls. The greeter is intentionally not systemd-sandboxed because the user session inherits its sandbox; harden the compositor or session units instead. |
| Window management (`02-mangosettings.nix`) | Focus, tiling and window rules. |
| Master layout (`03-mangomaster.nix`) | Master and stack layout options. |
| Dwindle layout (`04-mangodwindle.nix`) | Dwindle tiling layout options. |
| Monocle and deck (`13-monocle-deck.nix`) | Monocle and deck tabbing, borders, gaps, corner radius and the title message bar. |
| Scroller layout (`05-scroller.nix`) | Horizontal scrolling window layout. |
| Workspaces (`06-mangoworkspaces.nix`) | Tags and workspaces, the special workspace, default and per-workspace layouts, named scratchpads and the overflow layout daemon. Overflow switches layout at a window count and restores the previous layout; floating windows are not counted. |
| Overview (`06-overview.nix`) | Overview mode selector, workspace overview, hot corner, jump mode, overcircle and `ALT+Tab` switcher behaviour. |
| Notifications (`07-notifications.nix`) | Notification popups. KAlarm owns date, time and recurring notices; battery alerts stay on Power and weather is a KAlarm command alarm. |
| Clipboard (`08-clipboard.nix`) | Clipboard history timing and persistence. The page installs and documents `ojuny-clipboard-doctor` for diagnosing copy and start-order issues. |
| On-screen display (`09-osd.nix`) | On-screen display popups for volume, brightness and similar transient feedback. |
| Sounds (`10-sounds.nix`) | Desktop sound effects for login, notifications, volume, charger and media events, plus the option to use the freedesktop sound theme. The Audio page installs that theme. |
| Screensaver (`11-screensaver.nix`) | Configurable ASCII screensaver command and idle timeout before the lock. |
| Night light (`12-nightlight.nix`) | Night mode schedule, fixed time or location, colour temperatures, transition duration, fullscreen pause and excluded applications. |

## 04-GUI

| Page | Behavior |
| --- | --- |
| Bar (`01-bar.nix`) | Bar preset dropdown, custom bar editor and widget catalog. Preset definitions live in `ojuny-desktop`; the template keeps the preset selector, custom bar and `@widget-preset` catalog. |
| Dock (`02-dock.nix`) | Dock appearance and behaviour. The dock is off by default. |
| Launcher (`03-launcher.nix`) | App launcher style, behaviour and plugin triggers. |
| Dashboard (`04-dashboard.nix`) | Dashboard cards, tabs and placement. The default sysmon card shows CPU, memory, disk, network and GPU metrics; sysmon metrics are edited in the card editor, not through nested `@option` comments. |
| Control center (`05-controlcenter.nix`) | Control center widgets, pages and layout editing. |
| Ojuny menu (`06-menu.nix`) | Nix-managed application menu tree. The `menu` widget reads and writes only `desktop.ojuny.dankMenu.menu`; patches and non-GUI modules add rows through `desktop.ojuny.dankMenu.extraEntries.<id>`, which are merged at build time and never removed by a GUI save. A toggle is a `checked` Run Command row, and patch actions are Run Command rows that call the patch command. |
| Dot and floating island (`07-dot.nix`) | Optional standalone dot and free-floating island surfaces, their size, colour, screens, shortcut routing and notification behaviour. Both are off by default and never change the selected bar. |

## 05-Applications

| Page | Behavior |
| --- | --- |
| Installed applications (`01-applist.nix`) | System-wide base packages, the default file manager (`dux-files` as `dfiles`), default MIME associations and other default desktop entries. |
| Multimedia (`02-multimedia.nix`) | Media player, image viewer, OBS, Audacity, GIMP, creative tools and calculator selection plus media tooling. |
| Office (`03-office.nix`) | LibreOffice, its document MIME defaults, ArtCraft apps and notes tools. |
| Vesktop (`04-vesktop.nix`) | Discord client install, autostart and per-user settings. |
| Gaming (`05-steam.nix`) | Steam, Steam theming, Proton GE, legacy DXVK-Sarek Proton, Windows compatibility tools, GameMode, controller driver, Steam Input on Wayland, gamescope session, and Steam firewall ports. Steam is off by default. |
| KDE Connect (`06-kdeconnect.nix`, hidden) | Phone notifications, file transfer and remote input. It has no switch of its own: `kcd`, `sshfs` and the uinput device follow the DMS KDE Connect plugin. The plugin uses the `kcd` backend and opens firewall ports 1714 to 1764 to local and private addresses only. Remote input uses the RemoteDesktop portal. |
| Screenshots (`07-screenshot.nix`) | Screenshot capture, annotation, OCR with Tesseract language packs, the capture menu and screenshot keybinds in the always-active common mode. |
| App format compatibility (`08-appimage.nix`) | AppImage runtime and double-click handler, plus a Windows application engine selector. `none` leaves `.exe`, `.msi` and `.bat` unassociated. `wine` installs a shared stable WoW64 prefix with winetricks, DXVK, VKD3D-Proton, fsync, baseline Windows dependencies, optional VST and ASIO support, launchers, menu export and drive mapping; installed programs appear in the menu with their icons. `raven` installs the experimental sandboxed runtime with its own prefix and best-effort `.bat` support; failed launches write a report under `~/.local/state/ojuny/raven` and open a dialog with a survey-mode relaunch option. Neither engine affects Steam or Proton. |

## 06-Utility

| Page | Behavior |
| --- | --- |
| File search (`00-dsearch.nix`) | dsearch file indexer service, indexed paths, depth and tuning. |
| Files (`01-dux-files.nix`) | Dux Files policy keys, merged into `~/.config/dfiles/ui-settings.json` at activation without touching other keys or accounts. |
| Calendar (`02-dux-calendar.nix`) | Dux Calendar policy keys, merged into `~/.config/dankcal/ui-settings.json` at activation. Dux Calendar owns its initial view; it has no dashboard view yet. |
| System monitor (`03-dgop.nix`) | Optional dgop HTTP API for system resources, disabled by default. |
| Edit (`04-dux-edit.nix`) | Dux Edit text and document editor, enabled by default and set as the default graphical text editor; its settings are merged into `~/.config/dux/edit/settings.json`. |
| Web apps (`05-webapps.nix`) | Chromium-based web application desktop entries, keyed by id with enable, name, URL and optional icon. |
| DMS plugins (`06-plugins.nix`) | Plugins shipped with the desktop, including the menu, emoji launcher, KDE Connect, world clock, Nix monitor, local services, scratchpad helper and others. |

## 07-System

| Page | Behavior |
| --- | --- |
| Generated hardware (`00-hardware.nix`, no menu) | Filesystems, swap, kernel modules, CPU microcode and host platform. Written by `generate-hw`; do not hand-edit. |
| Host and imports (`00-host.nix`, `00-imports.nix`, no menu) | Host registration and the import list that decides which pages the host loads. |
| Secure Boot (`00-secureboot.nix`) | Optional Lanzaboote Secure Boot flow, the rEFInd `Other systems` helper switch and the recovery UKI switch, both under Boot entries. The recovery UKI is on by default; multiboot is off by default. |
| System (`01-configuration.nix`) | Kernel choice, Derived Minimal kernel feature switches, patches switch, repository path, package source controls, hostname, automatic time zone, time zone, locale, extra locale settings, console keymap, zswap, transparent huge pages and boot generation limit. `system.stateVersion` is present but not annotated. Kernel choices are LTS, latest, Zen, CachyOS latest, CachyOS LTS, Facter and Derived Minimal (Experimental). |
| Networking (`02-networking.nix`) | NetworkManager, Wi-Fi power saving, firewall, DNS, MAC and interface options, static hosts and the WireGuard profile folder with single-profile boot autoconnect. |
| Bluetooth (`03-bluetooth.nix`) | Bluetooth enable and power-on-at-boot, experimental features, Blueman applet and Bluetooth media controls. |
| Graphics (`04-graphics.nix`) | GPU vendor target, manual overrides and hybrid bus IDs, NVIDIA driver branch and open modules, legacy Intel and AMD options, Mesa offload, compute accelerators, 32-bit graphics, redistributable firmware and the independent Disable Visual Effects and Disable Animations switches. When a selected hardware profile owns the GPU, its drivers and PRIME settings take precedence. |
| Hardware profile (`09-facter.nix`) | Read-only detected model, profile, state, effective GPU layout and source, plus a profile dropdown. `auto` uses the detection table; a concrete profile is a manual override applied with `nix run .#regenerate-hardware -- --profile-only`. |
| Power (`05-power.nix`) | Charge limit, battery alerts, power profiles, lid policy, stay-awake programs, idle and lock timeouts, suspend behaviour, power menu actions and custom power commands. |
| Lock screen (`06-lock.nix`) | Lock behaviour, fingerprint and security-key authentication, lock screen widgets, display colours, video screensaver and related authentication options. |
| Plymouth (`07-plymouth.nix`, hidden) | Stylix-coloured Plymouth boot splash with the Ojuny logo and greeter handoff. |
| Accessibility (`08-accessibility.nix`) | Orca screen reader, BRLTTY, high-contrast palette, ICC colour profile, mono audio, reduced motion, wvkbd on-screen keyboard with tray and auto-show controls, and accessibility keybinds including mouse mode. |
| Mounts (`10-mounts.nix`) | Additional internal mounts, external media services, passwordless mounting, synchronous USB writes, write-cache disabling, periodic TRIM, btrfs scrub and filesystem tools. |

## Patches

`Patches` is an unprefixed category that appears after `07-System`. The System page must have `Enable patches` on for the patch gate to apply patch modules. Six patches are pre-included and each has its own page and switch: Development, Docker, Flatpak, Nix shell, Remote Desktop and Virtualization. Installed registry patches add one page each.

- Development covers VSCodium, language servers and formatters, coding agents, project scaffolding and agent usage.
- Docker offers system or rootless mode, pruning and a declarative container set in system mode. It does not add users to the `docker` group.
- Flatpak installs Flatpak and Bazaar and declares no remote; Bazaar prompts to add Flathub on first launch.
- Nix shell adds package aliases for temporary `nix shell` environments.
- Remote Desktop installs selected clients, Waypipe, WayVNC and a session indicator for remote and capture activity.
- Virtualization enables libvirtd and virt-manager, guest boot and shutdown behaviour, optional TPM emulation and hooks. It does not add users to the `libvirtd` group; polkit authorises local sessions.

`ojuny-patches list available` lists registry entries. `ojuny-patches install <id>` places `<id>.nix` under `modules/patches`, where the patch gate imports it. The registry is the source of truth for patch names, metadata and content.

## Limits

- Annotated options must stay in a plain attribute set directly in a module body, not in a list literal, `map`, `forEach`, `lib.mkMerge` or `lib.optionalAttrs`. `lib.mkIf` is fine for gated logic, but the scanner does not descend into conditional bodies for annotations.
- The GUI edits the value span of an existing assignment. It cannot create an option, and dynamic attribute names (`${...}`) are not addressable. A value wrapped in a function call is not rewritten.
- The application menu editor reads and writes only `desktop.ojuny.dankMenu.menu`. Extra entries merged from `extraEntries` are never removed by a GUI save.
- Custom widgets own their data. The `facter` widget finds the first `facter.json`; the `docker` widget owns the container set; neither resolves arbitrary Nix expressions.
- Numeric controls must declare a unit through `unit` or the label. The dashboard sysmon group is edited by its card editor rather than `@option` comments.
- Selecting text in GTK applications is a general GTK and Wayland issue and is not a settings-GUI defect. The on-screen keyboard uses a native StatusNotifierItem tray, not the removed XEmbed tray.
- Pages for hidden host features or patches appear only when the host imports their module. The system-only checkbox hides pages the current host does not import, but it does not enable modules that are not imported.

## Sources

- [Settings menu taxonomy](https://github.com/ojuny-project/ojuny-template/blob/main/docs/02-settings-menu.md)
- [Settings GUI limitations](https://github.com/ojuny-project/ojuny-template/blob/main/docs/05-settings-gui-limitations.md)
- [Architecture and module shape](https://github.com/ojuny-project/ojuny-template/blob/main/docs/01-architecture.md)
- [Module tree](https://github.com/ojuny-project/ojuny-template/blob/main/docs/module-tree.md)
- [Hardware matrix](https://github.com/ojuny-project/ojuny-template/blob/main/docs/hardware-matrix.md)
- [External media](https://github.com/ojuny-project/ojuny-template/blob/main/docs/13-external-media.md)
- [ojuny-patches registry](https://github.com/ojuny-project/ojuny-patches)
