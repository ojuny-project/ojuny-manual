# Components and troubleshooting

> Status: implemented in source, untested end to end. Component behavior is described from `ojuny-desktop` at commit `34462aa`, the template modules and the component repositories. No live session diagnosis is recorded.

## What this covers

The applications and services that ship with the Ojuny desktop, including the default apps, Ghostty wrapper, KDE Connect, Dux shell plugins, Dux Files, Dux Edit, Dux Calendar, dsearch, dgop, the dux greeter, the login splash and wvkbd. It ends with checks for common problems and the limits of those checks.

## Default applications and wrappers

Firefox, Ghostty and Dux Files are the default applications in the template. The Installed applications page installs base command line and utility tools and selects the file manager (`dux-files` by default). The Browser page chooses Firefox, Chrome or Brave as the default browser and controls browser profiles, search engines, bookmarks and MIME defaults. Terminal binds and the startup terminal use `ojuny-ghostty`.

`ojuny-ghostty` loads the generated Ghostty configuration first, then the user's existing `$XDG_CONFIG_HOME/ghostty/config` and `config.ghostty` files, with default file loading disabled. Because later files win, existing user settings are preserved and override generated values. The generated file includes the Ojuny Ghostty settings and the Stylix base16 palette. The raw `ghostty` binary is not replaced, so calling `ghostty` directly bypasses the generated configuration.

KDE Connect is enabled as a user service, along with GVFS and the SSH agent prerequisites. The `dankKDEConnect` plugin uses the `kcd` backend and scans subdirectories by default. When the plugin is on, the template opens TCP and UDP ports 1714 to 1764 to local addresses only (RFC 1918, link-local and IPv6 ULA); it is the one default open port. Remote input goes through the RemoteDesktop portal and the template's `ojuny-remote-portal.nix` backend. `services.gvfs`, `programs.ssh.startAgent` and the `SSH_AUTH_SOCK` export in `environment.d/50-ssh-agent.conf` are enabled because Valent mounts the device under `/run/user/<uid>/gvfs` and runs `ssh-add`.

## Dux shell plugins

The Dux plugin registry is mapped into `desktop.ojuny.dux.plugins.<name>.src` with `mkDefault`. `dankMenu`, `dankKDEConnect`, `nixMonitor`, `localServices`, `scratchpadHelper` and `developerUtilities` are enabled by default because the default bar, control center and binds reference them. Their runtime dependencies are placed in the session `PATH`.

The template's Plugins page keeps `dankMenu`, `dankKDEConnect`, `nixMonitor`, `localServices`, `scratchpadHelper`, `developerUtilities`, `emojiLauncher`, `worldClock`, `screenCaptureToolbar`, `commandRunner`, `webSearch`, `virtualKeyboard` and `dankCalendarAgenda` enabled with template settings. It sets `managePluginSettings = true`, so `plugin_settings.json` is generated from `desktop.ojuny.dux.plugins`. The Nix monitor plugin uses `nix-cleaner` for its GC action and `nix-settings-gui` for its rebuild action, keeping the commands as blocking argument arrays so their console output and cancel behavior work. To disable a plugin, set `enable = false`; to pin a source, override `src`.

## Dux Files

`dux-files` provides the `dfiles` command and the default file manager. It owns directory, trash and remote scheme MIME defaults while selected, registers the Dux Files FileChooser portal backend when `fileManager.package = "dux-files"` and the portal flag is on, and runs a `dfiles` user unit. Nautilus and custom packages are alternatives on the Installed applications page.

The template Files page exposes Dux Files policy keys such as theme mode, default view, title bar, hidden files, sorting, density, thumbnails, sidebars, terminal, close behaviour and Vim keys. At activation, the template merges those keys into `~/.config/dfiles/ui-settings.json` and leaves every other key and account untouched. The template page and backend defaults differ slightly in places; the page value is the policy the template writes.

## Dux Edit

Dux Edit is a Go binary carrying its own QML interface on `dux-qt-runtime`. It replaces the DMS notepad, with tabs, drafts that survive a restart, crash recovery, syntax highlighting through Chroma, Markdown preview and formatting toolbar, spellcheck, find and replace with regular expressions, encoding and line-ending preservation, Simple and Advanced modes, a minimap and Vim keys. It saves root-owned files through polkit. The commands are `dedit` for the main window and `dedit -n <file>` for a separate window; `--line` and `--column` open at a position.

The template enables Dux Edit by default and sets it as the default graphical text editor on the Edit page. At activation, it merges the page's policy keys into `~/.config/dux/edit/settings.json` and leaves every other key untouched.

## Dux Calendar

Dux Calendar provides the calendar and tasks daemon (`dcal`). The template's Startup commands start `dcal run -d --hidden` once at login. The Calendar page enables Dux Calendar and exposes time format, first day of the week, tasks, reminders, default reminder lead time, snooze, notification sounds, week numbers, default event duration, persistent reminders, all-day reminders and their time, and close behaviour.

At activation, the template merges the page keys into `~/.config/dankcal/ui-settings.json` and leaves every other key and account untouched. Dux Calendar owns its initial view, so the page has no view control. It has no dashboard view yet, so a dashboard tab remains open work.

## dsearch and dgop

`dsearch` is the file search indexer. The template enables it by default as a user service through the `dux-search` Home Manager module, indexing `~` with a maximum depth of 6, hidden files excluded, EXIF extraction on, four workers and a maximum indexed file size of 2 MiB. Its HTTP API is disabled by default because it has no authentication; enable it only for a client that needs it. The File search page exposes these values.

`dgop` is the system resource monitor. Dux Modular Shell uses the embedded dgop library, so the standalone HTTP API is off by default. The System monitor page can enable the standalone `dgop server` user service on port 63484 for clients that call the HTTP API.

## Dux greeter and login splash

The greeter is `dux-greeter` on sway, enabled by the template on NixOS when the desktop layer is on. The template generates `settings.json` and `session.json` through `lib/mk-config.nix` and passes them as greeter configuration files, then sets the default session to `ojuny`. The template Login page controls auto-login (hidden by default), following lock screen widgets, remembering the last session and user, external PAM management, fingerprint login, U2F security-key login and the greeter widget layout. Greeter widget layout and lock-screen following need a save and rebuild.

The login splash is covered under [The session](session.md). Its asset directory is built with the logo, text and pre-rendered tips. Default background is `#242424`, foreground `#d5c4a1`, logo content 512 px, text gap 32 px and tip font 18 px. Tips are selected at random per splash instance; an empty `desktop.ojuny.splash.tips` hides the subtext. The Mango layer rule disables animation, blur and shadow for the splash namespace. The service is ordered on `mango-session.target` before `xdg-desktop-autostart.target` and does not delay the session target (`Type=exec`).

## wvkbd on-screen keyboard

The template uses the Ojuny fork of `wvkbd` (`wvkbd-ojuny`, version `0.21-ojuny`), which adds working pointer and touch input and exposes a NixOS module with a trigger script. `wvkbd` is a minimal wlroots on-screen keyboard: typing, modifier locking, layout switching, custom layouts and keymaps, custom colours, international layouts, an emoji layout, compose-key variants, copy keys, `--auto` input-method support and portrait/landscape layout switching. Signals hide (`SIGUSR1`), show (`SIGUSR2`) and toggle (`SIGRTMIN`) the keyboard; `--auto` requires a compositor with `zwp_input_method_v2`.

The template Accessibility page enables it, themes it with Stylix, and exposes auto-show, trigger application ids and title substrings, maximum width, tray toggle, portrait and landscape heights, corner rounding and label size. `SUPER+Alt+O` toggles the keyboard; the tray icon toggles it too. The template menu page also has a Settings Accessibility entry with an Auto-popup toggle for wvkbd, stored in `OJUNY_OSK_AUTO` in the user manager, and restarts the OSK service; the Nix option remains the default for the next login. Auto-show does not work in terminals and depends on the client's input-method path in GTK applications, so use the keybind, tray or trigger lists there.

## Troubleshooting

### A changed option has not appeared

Confirm the rebuild completed with `sudo ojuny rebuild`, then restart the shell with `ojuny dux restart`. If `ojuny` is not on the session `PATH`, log out and back in. Check that `ojuny dux status` reports the expected version, but do not treat that as proof of reload. For Mango settings, remember that `ojuny dux restart` does not restart the compositor; compositor options need a new session. Generated configuration is under `~/.config/mango/ojuny.toml` and `~/.config/dms`; confirming those are symlinks into the store path of the new generation is a useful check.

### The DMS keyboard page does nothing

DMS writes `~/.config/mango/dms/input.conf`, but Ojuny starts Mango with `-c ojuny.toml`. That file is inert unless it is added to `desktop.ojuny.mango.source`. Configure input on the template Input page or set `desktop.ojuny.mango.global` and `desktop.ojuny.mango.source` directly.

### The shell does not start or a plugin is missing

Check `ojuny doctor` for flake, host, patch and backend tool state, and inspect the user session journal with `journalctl --user -b`. A plugin enabled with `mkDefault` can be removed by setting `desktop.ojuny.dux.plugins.<name>.enable = false`, or its source can be overridden. After changing a plugin, rebuild and restart the shell. If a plugin's dependency is not on the session `PATH`, check that its package is in the session environment; `kdeconnect` and `iproute2` are part of the default session path.

### Clipboard history is missing or stale

Run `ojuny-clipboard-doctor` once per copy direction and once per start order before changing the autostart clipboard commands. It prints the session type, clipboard owners, Wayland and X11 previews, cliphist state, and running VSCodium and Ghostty processes and their protocol. Check that `wl-clip-persist`, both `wl-paste` watchers and `cliphist` are still in `desktop.ojuny.mango.execOnce` (the template Startup page lists them), and check the Clipboard page limits such as history size, entry size and clear-at-startup.

### Screenshots or OCR fail

Check that screenshot editing is enabled on the Screenshots page and that OCR is enabled with the needed Tesseract language packs. The capture keys are in the always-active common mode and call `dms screenshot`, `ojuny-screenshot-menu`, `ojuny-capture-text`, `ojuny-capture-qr` or `dms screenshot scroll`. Those commands need the template helper packages and the shell running. If a bind does nothing, confirm the bind command is on the session path.

### On-screen keyboard does not auto-show

`--auto` needs a client that enables text-input-v3. Terminals never trigger it and GTK applications depend on their input-method path. Use `SUPER+Alt+O`, the tray toggle, or add the application id or title to the auto-show lists on the Accessibility page. Check that the `ojuny-osk-trigger` user service is running and that `OJUNY_OSK_AUTO` has the expected value if the menu auto-popup toggle was changed.

### Splash stays on screen

The splash normally ends when the desktop is ready, with a fallback timeout (`desktop.ojuny.splash.seconds`, 60 seconds by default). Escape exits if the compositor grants exclusive keyboard focus. `ojuny-splash-quit` (run on every Mango reload by the template's Startup page) and `ojuny-login-splash --quit` signal all instances that share the same `XDG_RUNTIME_DIR`. If the splash is stuck, check those conditions and the layer rule that disables animation for `ojuny-login-splash`.

### Night mode or gamma is not applied

Night light scheduling lives in `desktop.ojuny.dux.session` and the template Night light page; the current mode, schedule, temperatures, transition and excluded apps are generated into the session copy. Panel gamma and contrast use `dms ipc call night gamma|contrast` and need DMS API v34 or newer. Check the session settings and the display page. Night light depends on accurate time, and location mode depends on location data.

### Display output or mirroring looks wrong

Replace the generic `eDP-1` and `HDMI-A-1` monitor rules with the outputs the machine reports. Check monitor rule fields, scaling, HDR depth and renderer requirements on the Display page. Gamma and contrast are separate from HDR settings. The template does not prune disconnected outputs, so remove stale rows yourself.

### Login screen or greeter configuration is stale

Greeter widget layout and mirroring the lock screen require save and rebuild. Check the Login page values and that the generated `settings.json` and `session.json` are the ones passed through `programs.dms-greeter.configFiles`. If the greeter session does not offer `ojuny`, check `services.displayManager.defaultSession` and the Home Manager session path limitation.

### Default application wrapper not used

Terminal binds use `ojuny-ghostty`, not `ghostty`. If a terminal started outside those binds ignores the generated theme or configuration, it is probably the raw binary or a different application. Likewise, file manager associations are set on the Installed applications page and only cover the MIME types assigned there.

## Limits of these checks

- No end-to-end session has been recorded as tested. Diagnostics describe the code and the expected paths, not a verified recovery run.
- `ojuny dux status` is a version check. It does not prove the shell restarted or that a setting was loaded.
- The settings GUI and rebuild path validate syntax and control types; they do not evaluate or test boot health. Runtime changes can be discarded by reload or rebuild.
- Component behavior depends on the template modules and installed packages. The desktop layer alone does not install every component or template helper command.
- The Dux Files, Dux Edit, Dux Calendar and dsearch policy merges intentionally preserve unknown keys and accounts. A hand edit to those files can be overwritten for the policy keys on the next activation.
- Dux Calendar has no dashboard view yet. The wvkbd auto-show path does not cover every client. Remote KDE Connect input uses gamescope's Xwayland display in the console template and is not a universal Wayland input path.
- Performance, memory and install time have not been measured.

## Related pages

- [Surfaces](surfaces.md)
- [Configuration](configuration.md)

## Sources

- [ojuny-desktop README](https://github.com/ojuny-project/ojuny-desktop#readme)
- [ojuny-desktop plugin defaults](https://github.com/ojuny-project/ojuny-desktop/blob/main/lib/defaults/plugins.nix)
- [ojuny-desktop design](https://github.com/ojuny-project/ojuny-desktop/blob/main/DESIGN.md)
- [Template plugins page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/06-utility/06-plugins.nix)
- [Template Dux Files page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/06-utility/01-dux-files.nix)
- [Template Dux Edit page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/06-utility/04-dux-edit.nix)
- [Template Dux Calendar page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/06-utility/02-dux-calendar.nix)
- [Template dsearch page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/06-utility/00-dsearch.nix)
- [Template dgop page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/06-utility/03-dgop.nix)
- [Template settings menu](https://github.com/ojuny-project/ojuny-template/blob/main/docs/02-settings-menu.md)
- [Dux Edit README](https://github.com/duxlabs-dev/dux-edit#readme)
- [wvkbd README](https://github.com/jjsullivan5196/wvkbd#readme)
