# ojuny-welcome

> Status: first implementation with a fixed page list, GTK wizard shell, completion state, and next-steps window. The source and README describe the behavior; no end-to-end manual run is recorded in the repository documentation.

## What this covers

How `ojuny-welcome` starts, which pages it presents, how it stores state and flake path, when it writes settings, what the next-steps screen does, and where the wizard's control stops. It is the first-boot setup wizard for the Ojuny template flake; it is not a general settings editor.

## Enable it

The mainline Ojuny template imports the `ojuny-welcome` flake input and sets `services.ojuny-welcome.enable = true` in the host imports module. The module option itself defaults to `false`. Enabling it adds the package to `environment.systemPackages` and installs `/etc/xdg/autostart/ojuny-welcome.desktop` with `Exec=ojuny-welcome --autostart`. The package also installs the `org.ojuny.Welcome.desktop` launcher entry, which runs `ojuny-welcome` without `--autostart`.

The **System configuration** page has an advanced **Binaries** group with **Welcome** and **Welcome release tag** controls for the package source. Rebuild with `sudo ojuny rebuild`.

For temporary execution from the flake:

```sh
nix run github:ojuny-project/ojuny-welcome
```

Pass `--reset` after `--` when running through `nix run` to restart the flow.

## Options and defaults

| Option | Type | Default | Purpose |
| --- | --- | --- | --- |
| `services.ojuny-welcome.enable` | boolean | `false` | Install the wizard package and the `--autostart` desktop entry. |
| `services.ojuny-welcome.package` | package | the flake's `ojuny-welcome` package | Package that provides the executable. |

There are no other module options.

## Start, state, and arguments

The executable accepts:

- `--autostart`: open the wizard unless setup is already complete; exit immediately with status 0 when `setup_completed` is true.
- `--reset`: clear completion and start the flow from the first page.
- `--flake PATH`: use `PATH` as the configuration flake.
- `-h`, `--help`: print usage and exit.

The application ID is `org.ojuny.Welcome`. A second activation presents the existing window instead of opening a second wizard.

State is stored in `$XDG_CONFIG_HOME/ojuny-welcome/config.json`, or `~/.config/ojuny-welcome/config.json` when `XDG_CONFIG_HOME` is unset. `OJUNY_WELCOME_CONFIG` overrides the whole path without changing `XDG_CONFIG_HOME`. The JSON fields are `flake_path`, `terminal_command`, `rebuild_command`, `setup_completed`, `completed_at`, and `last_page`. Completion is recorded only after a successful save on the final page; `completed_at` is a Unix timestamp string. `--reset` clears `setup_completed`, `completed_at`, and `last_page`.

The flake path is resolved in this order: `--flake`, the saved `flake_path` in the welcome config, `OJUNY_FLAKE`, `/etc/ojuny/flake-path`, then `~/repos/nix-flake`. The resolved path is written back to the welcome config at startup. If the flake cannot be scanned, the error is printed to standard error and the wizard opens with an empty scan result.

The Ojuny live image module can pre-seed `~/.config/ojuny-welcome/config.json` with `{"setup_completed":true,"completed_at":"0"}` so the wizard does not appear in a live session.

## Pages

The page list is fixed in `src/pages.rs` and currently has fourteen pages, each rendered from controls discovered in the annotated flake source by the `nix-settings-gui` scanner and widget library:

1. **Monitors**: monitor arrangement, using the settings GUI monitor widget with physical identify windows and a layout editor.
2. **Audio**: PipeWire enable, sample rate, quantum, and JACK settings under `ojuny.audio.*`.
3. **Browser**: default web browser (`ojuny.browser.selected`).
4. **Layout**: default workspace layout (`ojuny.workspaces.defaultLayout`) with the animated layout preview.
5. **UI config**: bar preset, dock enabled, launcher style and size, menu toggle target, plus a **Starting layout** preset picker with Windows, macOS, Ojuny, and Island choices. The preset sets bar, dock, launcher, and menu together; the bar preset control has the line-art preview.
6. **Appearance**: Stylix polarity, palette, sans-serif and monospace fonts, and dark and light icon themes.
7. **Settings GUI**: preferences for `nix-settings-gui`. View mode is List or Categories and requires restarting `nix-settings-gui`; runtime switches are Apply changes immediately, Expand setting details, Sync git on open and save, Reload mango after rebuild, and Reload DMS after rebuild. This page writes `~/.config/nix-settings-gui/config.json` immediately when a control changes and preserves other keys in that file.
8. **Hardware**: hardware profile and graphics override. The GPU override control is hidden when the facter report matches a known profile; it is shown when `modules/facter.json` (preferred) or the first discovered `facter.json` is missing, unreadable, unparsable, or unmatched. The search skips hidden directories, `result`, `result-*`, and `target`.
9. **Boot**: multiboot enable and recovery UKI enable.
10. **Applications**: Steam, Vesktop, office suite, craftapps, Obsidian, OBS, GIMP, and Kdenlive switches.
11. **Sources**: nixpkgs channel picker, `ojuny.binaries.mode`, and `ojuny.manual.source`. The channel picker edits `flake.nix` immediately, rewriting the `nixpkgs` input URL to `github:NixOS/nixpkgs/<channel>` or inserting the input when absent. The other controls follow the normal final-save flow.
12. **Nix settings**: `nixpkgs.config.allowUnfree`, `nix.settings.auto-optimise-store`, `nix.gc.automatic`, and `ojuny.nix.maxJobs`.
13. **App compatibility**: AppImage support and the Windows application engine.
14. **Patches**: the patches engine and the development, Docker, Flatpak, nix-shell, remote desktop, and virtualization patch switches.

A page control is rendered only when the scanned flake contains the corresponding annotated option. A missing path is shown as `<path> is not present in this configuration` instead of a control. The README lists older page names; the page list above follows the current `src/pages.rs`.

The **Settings GUI** page and the **Sources** nixpkgs channel picker write immediately. Every other control is staged in the widget tree; **Next** advances through pages, and clicking **Next** on the last page calls the settings GUI edit engine to apply all collected edits to the flake files. A successful save reports the number of files written, marks setup complete, saves the welcome config, and switches to the next-steps screen. A failed save stays in the wizard and displays `Cannot save: ...`; completion is not marked. Closing before the final save discards staged widget changes from the other pages.

## Next steps and rebuild

After completion the window shows **Next steps**:

- **Rebuild the system**: apply the saved settings and rebuild now.
- **Update your system**: open `nix-settings-gui`.
- **Set up Secure Boot**: open `nix-settings-gui --page Secure`.
- **Read the manual**: open `ojuny-manual`.
- **Visit the website**: open `https://ojuny-project.github.io/`.
- **Re-run the setup wizard**: reset completion and show the wizard from page one.

The **Next** button changes to **Open settings** on the next-steps screen and opens `nix-settings-gui`.

The rebuild action resolves its command from `~/.config/nix-settings-gui/config.json` first (`rebuild_command`), then `rebuild_command` in the welcome config, then the default `sudo ojuny rebuild`. It resolves the terminal in the same order from `terminal_command`, defaulting to `ghostty -e zsh -c`. If the terminal string contains `{cmd}`, the command replaces it; otherwise the command is appended as a shell-quoted argument. The composed string is started with `sh -c` without waiting for it to finish, and the status line changes to `Rebuilding...`. For a rebuild outside the wizard, use `sudo ojuny rebuild`.

## Limits and security notes

- The page list and control set are fixed in the binary. Pages depend on `@option` annotations and scanner support in the scanned flake. A template without those paths shows missing-option notices and an empty or partial wizard. The scanner shares the settings GUI limitations, so options inside expressions the scanner does not walk are not shown.
- Most edits are applied only when the last page is finished. Closing the wizard before that point discards staged changes. There is no per-page save, draft state, or undo for flake edits; the flake's Git history is the recovery path. The saved `last_page` field is not updated by the current source.
- The flake path is written to the welcome config at startup even if the scan fails. A bad path does not block the window, but controls will be missing until the path is fixed.
- The rebuild action runs whatever command is stored in the user's `nix-settings-gui` config or welcome config through the configured terminal using `sh -c`. That command can include `sudo` and therefore can run privileged code from local config. The wizard only spawns the terminal command and does not wait for, validate, or roll back the rebuild.
- The Settings GUI page writes its preferences immediately and notes that the List/Categories style takes effect only after `nix-settings-gui` restarts. The Sources page rewrites `flake.nix` before the final save.
- No end-to-end wizard run is recorded in the repository documentation.

## Sources

- [ojuny-welcome README](https://github.com/ojuny-project/ojuny-welcome/blob/main/README.md)
- [NixOS module and autostart entry](https://github.com/ojuny-project/ojuny-welcome/blob/main/modules/nixos.nix)
- [Page definitions](https://github.com/ojuny-project/ojuny-welcome/blob/main/src/pages.rs)
- [Startup, state, saving, next steps, and rebuild](https://github.com/ojuny-project/ojuny-welcome/blob/main/src/main.rs)
- [State file schema and settings GUI preferences](https://github.com/ojuny-project/ojuny-welcome/blob/main/src/config.rs)
- [Autostart desktop entry](https://github.com/ojuny-project/ojuny-welcome/blob/main/ojuny-welcome.desktop)
- [Template host imports](https://github.com/ojuny-project/ojuny-template/blob/main/modules/07-system/00-imports.nix)
- [Live image completion seed](https://github.com/ojuny-project/ojuny-liveimg/blob/main/modules/liveimg.nix)
