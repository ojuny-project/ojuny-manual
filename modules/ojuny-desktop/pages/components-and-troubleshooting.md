# Components and troubleshooting

> Status: implemented in source, untested end to end. Component behavior is described from `ojuny-desktop` at commit `34462aa`, the template modules and the component repositories. No live session diagnosis is recorded.

## What this covers

The Dux component integration that ships with the Ojuny desktop: KDE Connect, the template's plugin settings, Dux Files, Dux Edit, Dux Calendar, dsearch and dgop. It ends with diagnostic checks and their limits.

Default applications, wrappers, plugin defaults and configuration generation are covered under [Configuration](configuration.md). Greeter and login splash integration is under [The session](session.md), shell surfaces are under [Surfaces](surfaces.md), and the on-screen keyboard is owned by the wvkbd page in the wvkbd module.

## KDE Connect

KDE Connect is enabled as a user service, along with GVFS and the SSH agent prerequisites. The `dankKDEConnect` plugin uses the `kcd` backend and scans subdirectories by default. When the plugin is on, the template opens TCP and UDP ports 1714 to 1764 to local addresses only (RFC 1918, link-local and IPv6 ULA); it is the one default open port. Remote input goes through the RemoteDesktop portal and the template's `ojuny-remote-portal.nix` backend. `services.gvfs`, `programs.ssh.startAgent` and the `SSH_AUTH_SOCK` export in `environment.d/50-ssh-agent.conf` are enabled because Valent mounts the device under `/run/user/<uid>/gvfs` and runs `ssh-add`.

## Template plugin settings

The template's Plugins page keeps `dankMenu`, `dankKDEConnect`, `nixMonitor`, `localServices`, `scratchpadHelper`, `developerUtilities`, `emojiLauncher`, `worldClock`, `screenCaptureToolbar`, `commandRunner`, `webSearch`, `virtualKeyboard` and `dankCalendarAgenda` enabled with template settings. It sets `managePluginSettings = true`, so plugin settings are generated from `desktop.ojuny.dux.plugins`. The Nix monitor plugin uses `nix-cleaner` for its GC action and `nix-settings-gui` for its rebuild action, keeping the commands as blocking argument arrays so their console output and cancel behavior work. Plugin defaults and source overrides are described under [Configuration](configuration.md).

## Dux Files

File manager selection, the default `dfiles` command, MIME defaults and portal registration are covered under [Configuration](configuration.md). The template Files page exposes Dux Files policy keys such as theme mode, default view, title bar, hidden files, sorting, density, thumbnails, sidebars, terminal, close behaviour and Vim keys. At activation, the template merges those keys into `~/.config/dfiles/ui-settings.json` and leaves every other key and account untouched. The template page and backend defaults differ slightly in places; the page value is the policy the template writes.

## Dux Edit

Dux Edit is a Go binary carrying its own QML interface on `dux-qt-runtime`. It replaces the DMS notepad, with tabs, drafts that survive a restart, crash recovery, syntax highlighting through Chroma, Markdown preview and formatting toolbar, spellcheck, find and replace with regular expressions, encoding and line-ending preservation, Simple and Advanced modes, a minimap and Vim keys. It saves root-owned files through polkit. The commands are `dedit` for the main window and `dedit -n <file>` for a separate window; `--line` and `--column` open at a position.

The template enables Dux Edit by default and sets it as the default graphical text editor on the Edit page. At activation, it merges the page's policy keys into `~/.config/dux/edit/settings.json` and leaves every other key untouched.

## Dux Calendar

Dux Calendar provides the calendar and tasks daemon (`dcal`). The template's Startup commands start `dcal run -d --hidden` once at login; startup commands are described under [The session](session.md). The Calendar page enables Dux Calendar and exposes time format, first day of the week, tasks, reminders, default reminder lead time, snooze, notification sounds, week numbers, default event duration, persistent reminders, all-day reminders and their time, and close behaviour.

At activation, the template merges the page keys into `~/.config/dankcal/ui-settings.json` and leaves every other key and account untouched. Dux Calendar owns its initial view, so the page has no view control. It has no dashboard view yet, so a dashboard tab remains open work.

## dsearch and dgop

`dsearch` is the file search indexer. The template enables it by default as a user service through the `dux-search` Home Manager module, indexing `~` with a maximum depth of 6, hidden files excluded, EXIF extraction on, four workers and a maximum indexed file size of 2 MiB. Its HTTP API is disabled by default because it has no authentication; enable it only for a client that needs it. The File search page exposes these values.

`dgop` is the system resource monitor. Dux Modular Shell uses the embedded dgop library, so the standalone HTTP API is off by default. The System monitor page can enable the standalone `dgop server` user service on port 63484 for clients that call the HTTP API.

## Troubleshooting

### A change, plugin or shell problem

Apply and verify changes with the steps under [Configuration](configuration.md); switch, boot and test rebuild modes belong to the Build and rebuild page in the cli module. Check `ojuny doctor` for flake, host, patch and backend tool state, and inspect the user session journal with `journalctl --user -b`. Plugin enable and source overrides, session `PATH` dependencies and the inert DMS keyboard file are described under [Configuration](configuration.md); configure input on the template Input page.

### Clipboard, screenshots and OCR

Clipboard startup entries are under [The session](session.md), and clipboard defaults and the clipboard-doctor procedure are described under Clipboard in [Surfaces](surfaces.md).

Check that screenshot editing is enabled on the Screenshots page and that OCR is enabled with the needed Tesseract language packs. The capture binds are in [Keybinds](keybinds.md); commands such as `dms screenshot`, `ojuny-screenshot-menu`, `ojuny-capture-text`, `ojuny-capture-qr` and `dms screenshot scroll` need the template helper packages on the session `PATH` and the shell running.

### Pointers for other surfaces

- Night light, gamma and contrast are covered under [Surfaces](surfaces.md); monitor rules and output rows are under [Windows and workspaces](windows-and-workspaces.md).
- Greeter widget layout, lock screen mirroring and default session are covered under [The session](session.md); the Home Manager session path limitation is under [Configuration](configuration.md).
- On-screen keyboard auto-show and its service checks are covered by the wvkbd page in the wvkbd module.
- Splash flags, timeout, Escape, `--quit`, runtime directory and limits are covered by the Ojuny Login Splash page in the ojuny-login-splash module; splash wiring is under [The session](session.md) and the default layer rule is under [Windows and workspaces](windows-and-workspaces.md).
- The terminal wrapper and MIME defaults are covered under [Configuration](configuration.md).

## Limits of these checks

- Component behavior depends on the template modules and installed packages. The desktop layer alone does not install every component or template helper command.
- The Dux Files, Dux Edit, Dux Calendar and dsearch policy merges intentionally preserve unknown keys and accounts. A hand edit to those files can be overwritten for the policy keys on the next activation.
- Console-template KDE Connect input scope is described under Controllers and Steam in the console module.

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
