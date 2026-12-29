# Configuration

> Status: implemented in source, untested end to end. Generation and linking are described from `ojuny-desktop` at commit `34462aa` and the template settings pages.

## What this covers

How Nix options become MangoWM TOML and Dux Modular Shell JSON, where the generated files are linked, what owns the link map and wrappers, how settings reload at runtime and after a rebuild, and the main option collections and default applications. It does not list every option; the repository's `options.md` and `options.generated.md` are the option reference.

## How configuration is generated

All options live under `desktop.ojuny.*` and are shared by the NixOS and Home Manager modules. The shared definitions are in `lib/ojuny-options.nix`. `lib/mk-config.nix` turns those values into output documents: `mangoToml`, `duxJson`, the clipboard settings, the keybind cheatsheet JSON and the plugin settings JSON. Two helpers do the rendering: `lib/to-toml.nix` writes ordered TOML for the Mango schema, and `lib/to-binds.nix` converts bind groups into TOML bind tables and cheatsheet JSON.

Supporting generators include `lib/mk-ghostty-config.nix` for the Ojuny Ghostty settings and base16 palette, `lib/defaults/*.nix` for default Mango, Dux, clipboard, plugin and bar preset values, `lib/mk-plugin-defaults.nix` for plain plugin defaults in the nested runner and `mkDefault`-wrapped defaults in the modules, and `lib/stylix-colors.nix` for mapping Stylix base16 colours to Mango global colour tokens. `lib/mk-ojuny.nix` also builds `ojuny-snap` from `lib/scripts/ojuny-snap.sh` for the Super+H nine-zone snapping behavior.

`lib/mk-ojuny.nix` builds the store paths and returns `mangoConfigFile`, `duxConfigDir`, `configLinks` and the wrappers. The generated Mango file is a stable link at `~/.config/mango/ojuny.toml`, and the Mango wrapper passes that path with `-c`. The link sits beside any user-owned `config.toml` or `config.conf`, so the two formats do not overwrite each other. Mango's watcher matches events by exact path, so only `ojuny.toml` triggers a reload. `desktop.ojuny.mango.source` adds extra config files after the generated one; `desktop.ojuny.mango.exec` runs commands on each reload.

Dux Modular Shell receives a different treatment. Its generated tree includes `config.d/00-ojuny.json`, `clsettings.json`, `cheatsheets/binds.json`, `plugin_settings.json` and plugin sources. Each generated file is symlinked individually into `~/.config/dms`. That directory stays a real, writable directory because Dux Modular Shell creates and updates its own files there; there is no `XDG_CONFIG_HOME` override.

The session document deserves a separate note. It is a writable copy in `~/.local/state/dms`, not a symlink. The wrapper seeds `session.json` on `dms run` and the generated session replaces it only when the generated session changes, so runtime state such as wallpaper cycling survives a restart.

The template writes snap settings to `/etc/ojuny/snap.conf` on NixOS and `~/.config/ojuny/snap.conf` on Home Manager. `ojuny-snap` sources the user file first and the system file second on every keypress, so new values apply on the next press without restarting the session. The script also has built-in defaults.

## Option collections

The most common option groups are:

- `desktop.ojuny.enable`: enable the desktop layer.
- `desktop.ojuny.mango.global`, `env`, `var`, `execOnce`, `exec`, `source`, `rules`, `binds`, `mousebind`, `axisbind`, `gesturebind` and `switchbind`: Mango configuration.
- `desktop.ojuny.dux.settings`: Dux `settings.json` scalar and top-level attributes.
- `desktop.ojuny.dux.session`: values seeded into the Dux session document, including wallpaper and night light keys.
- `desktop.ojuny.dux.clipboardSettings`: clipboard `clsettings.json`.
- `desktop.ojuny.dux.barConfigs`, `dockConfigs`, `controlCenterWidgets`, `dashCards`, `dashTabs` and `dashOptions`: collection edits rendered to arrays.
- `desktop.ojuny.dux.plugins.<name>`: enablement, source and settings for Dux plugins.
- `desktop.ojuny.dankMenu.menu` and `extraEntries`: the structured application menu.
- `desktop.ojuny.defaultApps`: packages added to the session path for default binds.
- `desktop.ojuny.fileManager`: file manager package, portal registration and command.
- `desktop.ojuny.stylix.enable`: map the Stylix palette to Mango colours. Stylix must be imported first, and the template enables it from the Theme page.
- `desktop.ojuny.wallpaper`: preset, custom image, user directory and cycling inclusion.
- `desktop.ojuny.splash`: splash enablement, timeout, fades and tips.

The convenience collections are keyed by id rather than written as raw lists. Each entry may set `_order` (integer, default 1000); entries are emitted as an array sorted by `_order`, with ties broken alphabetically by id. The entry's attribute key becomes its `id` in the generated JSON. Nested widget lists such as `barConfigs.<id>.leftWidgets`, `dockConfigs.<id>.widgets` and weather widgets use the same ordering rule. Raw array forms for a collection key are ignored when the convenience option is set, because the convenience option always wins. The template's bar, dock, dashboard and control-center editors write these collections.

The `desktop.ojuny.dms.*` path is the old name for `desktop.ojuny.dux.*`. It still evaluates with a warning.

## Link map and wrappers

`lib/mk-linker.nix` writes `ojuny-config`. It places the `configLinks` into the user config directory, seeds `session.json` (also through `--seed`), touches the Dux first-launch marker, and clears a stale `~/.config/DankMaterialShell` symlink without fighting the upstream `DankMaterialShell -> dms` migration. If `ojuny` is not installed, the wrapper still runs the linker on session start.

The wrappers are separate derivations:

- `lib/mk-mango-wrapper.nix` creates the Mango wrapper. It runs `ojuny-config --links-only`, then starts Mango with `-c ~/.config/mango/ojuny.toml`.
- `lib/mk-dux-wrapper.nix` creates the Dux wrapper installed as `dms`. It seeds `session.json` when run as `dms run`, supplies the Dux runtime `PATH`, and starts the shell. The Dux stack receives `dux-qt-runtime` through its own flake inputs.
- `lib/mk-ghostty-wrapper.nix` creates `ojuny-ghostty`, which loads the generated Ghostty config first and then the user's existing `$XDG_CONFIG_HOME/ghostty/config` and `config.ghostty` files, with default file loading disabled. Later files win, so existing user settings are preserved and override generated values. The generated file includes the Ojuny Ghostty settings and the Stylix base16 palette. The raw `ghostty` binary is not replaced, so calling `ghostty` directly bypasses the generated configuration.
- `lib/file-manager.nix` resolves the file manager package, desktop id, keybind command, MIME defaults and portal flag.
- `lib/dank-menu.nix` serialises the structured menu tree to JSON and filters null or empty values.

On NixOS, a user `ojuny-config` oneshot with `restartTriggers` handles every user. On Home Manager, `xdg.configFile` places the same links and an `ojuny-config --seed` user service runs as the user.

## Applying a change

A desktop change is a Nix change. Edit the option or the template settings page, save, and rebuild:

```sh
sudo ojuny rebuild
```

See Build and rebuild in the cli module for switch, boot and test modes. Activation repoints the generated links, but the running processes do not pick them up by themselves. Restart the shell:

```sh
ojuny dux restart
```

If `ojuny` is not available in the session, log out and back in. If a compositor setting changed, log out and back in or restart the compositor, accepting that every window in the session closes. Verify the change by reopening the relevant surface or checking the running shell. `ojuny dux status` only runs `dms --version`; it is a version check, not a reload check.

Template pages carry an `applyCommand`. The settings GUI's "Apply changes immediately" preference and the runtime apply path are owned by the Settings menu page in the settings-menu module. Apply commands such as `dms ipc call settings set ...`, `mmsg dispatch setoption,...` and `dms ipc call night ...` change the running session only; the persistent value is still the Nix assignment. Some values, such as collection layouts or options that only affect startup, need a rebuild and restart regardless.

## Plugins, default applications and file manager

`desktop.ojuny.dux.plugins.<name>` takes `enable`, `src` and `settings`. `lib/defaults/plugins.nix` maps every plugin from the Dux plugin registry to a default source and disables it, then enables `dankMenu`, `dankKDEConnect`, `nixMonitor`, `localServices`, `scratchpadHelper` and `developerUtilities` by default because the default bar, control center, menu and binds reference them. The modules wrap registry sources in `mkDefault`, so a consumer can override `src` to pin a plugin or set `enable = false` to remove it. Runtime dependencies such as `iproute2` and `kdeconnect-kde` are part of the session `PATH`; the KDE Connect service, ports, portal and SFTP prerequisites are covered under [Components and troubleshooting](components-and-troubleshooting.md).

Firefox, Ghostty and Dux Files are the default applications in the template. The Installed applications page installs base command line and utility tools and selects the file manager (`dux-files` by default). The Browser page chooses Firefox, Chrome or Brave as the default browser and controls browser profiles, search engines, bookmarks and MIME defaults. Terminal binds and the startup terminal use `ojuny-ghostty`, whose wrapper behavior is listed above.

The file manager defaults to `dux-files` with `dfiles` as its command, runs a `dfiles` user unit and enables the Dux Files FileChooser portal. Choosing `nautilus` or `custom` changes the package, command, desktop id, MIME defaults and portal registration. The template's Installed applications page selects the file manager and owns directory, trash and remote scheme defaults; Dux Files UI policy keys and their activation merge are covered under [Components and troubleshooting](components-and-troubleshooting.md).

## Home Manager specifics

The Home Manager module takes the same options. It installs the session, file manager and portal, wallpaper handling, Ghostty wrapper and a session entry. It places links through `xdg.configFile` and runs `ojuny-config --seed` as a user service. The session entry lives at `$profile/share/wayland-sessions/ojuny.desktop`; GDM and LightDM do not scan the user profile, so link it into `/usr/share/wayland-sessions` or configure the display manager.

## Limits

- Generated files under `~/.config` are symlinks into the store. Editing `~/.config/dms/00-ojuny.json` or `~/.config/mango/ojuny.toml` changes the running system only until the next activation. Store-path files are also read-only to the settings GUI.
- Activation and restart are separate steps. A rebuilt link is not live in the running shell until Dux Modular Shell and, where needed, MangoWM restart. Restarting Dux Modular Shell does not restart the compositor.
- The Mango watcher matches exact paths, so only a change to `ojuny.toml` triggers reload; changes to a sourced file need the documented reload path.
- DMS writes its own keyboard configuration to `~/.config/mango/dms/input.conf`, but Ojuny launches Mango with `-c ojuny.toml`. That file is inert unless it is added to `desktop.ojuny.mango.source`; the Input page is the supported control.
- Collection forms always override raw arrays. A raw array edit on a key owned by a convenience collection has no effect.
- `ojuny-desktop` carries its own `nixpkgs` pin and its inputs follow it. A consumer that leaves that pin unfollowed builds the shell stack against the desktop flake's nixpkgs, which can differ from the system's, at the cost of a second evaluation and the chance of a revision mismatch.
- Options the layer does not expose require raw `mango.global`, `mango.binds`, `dux.settings` or another raw attribute; some runtime state is intentionally unexposed.
- No build, reload, install-time, performance, disk or memory figure has been recorded as tested.

## Related pages

- [The session](session.md)
- [Desktop layer](desktop-layer.md)
- [Components and troubleshooting](components-and-troubleshooting.md)

## Sources

- [ojuny-desktop README](https://github.com/ojuny-project/ojuny-desktop#readme)
- [ojuny-desktop option reference](https://github.com/ojuny-project/ojuny-desktop/blob/main/options.md)
- [ojuny-desktop design](https://github.com/ojuny-project/ojuny-desktop/blob/main/DESIGN.md)
- [Template input page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/02-core/02-input.nix)
- [Template settings menu](https://github.com/ojuny-project/ojuny-template/blob/main/docs/02-settings-menu.md)
