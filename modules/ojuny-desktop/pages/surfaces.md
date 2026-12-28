# Surfaces

> Status: implemented in source, untested end to end. Defaults are taken from the template desktop pages and `ojuny-desktop/lib/defaults`. No session has been recorded as tested.

## What this covers

The shell surfaces supplied by Dux Modular Shell and the template: bar, dock, launcher, dashboard, control center, application menu, notifications, clipboard, on-screen display, sounds, lock screen, night light, screensaver, dot and floating island, login splash, on-screen keyboard and the default theme and wallpaper handling. It describes what is on by default and where each surface is controlled, not every widget field.

## Shared configuration

Every surface is configured from the same `desktop.ojuny.*` option tree. The shell reads its generated JSON under `~/.config/dms`, described in [Configuration](configuration.md). Template pages under `04-gui` and `03-desktop` write the corresponding options and use `dms ipc call settings set ...` apply commands where a value can change in the running shell immediately. Collection edits such as bar, dock, dashboard and control-center layouts need a save and rebuild.

The template's Dux settings coverage ledger counts 1099 of 1418 settings leaves as covered at the recorded revision, with theme, font, icon, cursor, wallpaper and matugen values owned by Stylix, compositor and input keys owned by Mango, and runtime state left unexposed. A covered row means a control exists; it does not mean a build or session was run.

## Bar

The default bar is enabled, on the top edge, and uses the island shape. Its default widgets are:

- Left: workspace switcher, layout indicator, scratchpad helper and the KDE Connect widget.
- Centre: media, clock and weather.
- Right: system tray, clipboard, developer utilities, Nix monitor, local services and the control center button.

The template exposes a bar preset dropdown and a custom bar editor. The presets provided by `ojuny-desktop` are `caelestia`, `default`, `goth`, `none`, `sidebar-left`, `sidebar-right`, `simple-bar`, `simple-island`, `status`, `taskbar` and `custom`; `custom` uses the custom bar definition. The template keeps the preset dropdown (`ojuny.dux.barPreset`), the custom bar editor and the widget preset catalog, while the preset definitions live in `ojuny-desktop`. The custom bar page covers position, size, spacing, transparency, borders, shadows, island shape and motion, widgets, screens, auto-hide and outline options. Some controls apply through `dms ipc call bar ...`; layout edits require a rebuild.

The template also provides an independent dot and floating-island surface on the Dot and floating island page. Both are off by default and never change the selected bar. They have their own size, surface colour, placement, shared shortcut routing, notification and OSD behaviour. The legacy island controls also appear inside the bar page.

## Dock and launcher

The dock is disabled by default. Its default definition is a bottom dock in compact mode, with a launcher icon enabled, grouping by app, an item indicator, magnification off, transparency 1.0 and the trash item off. The template Dock page controls enablement, position, auto-hide and smart auto-hide, grouping, icon size, magnification, launcher options, trash and widgets. Runtime visibility switches use `dms ipc call dock ...`; other changes need a rebuild.

The launcher default style is `island`; the template offers `full`, `spotlight` and `island`. The full style is the large app drawer, spotlight is a small centred search bar, and island opens from the island bar. Built-in plugin triggers default to `cb` for clipboard search, `pw` for the power menu, `qrg` for QR generation and `?` for settings search. The template enables emoji, command runner, web search, virtual keyboard and other launcher-related plugins on its Plugins page and exposes trigger fields, visibility, app drawer layout, search history and appearance on the Launcher page. `SUPER+Space` opens the launcher by default.

## Dashboard and control center

The dashboard is a full-screen overview with cards, tabs and weather widgets. The template dashboard page enables the Overview, Media, Wallpaper, Weather, Wellbeing and Notifications tabs by default and exposes the card and weather-widget grid. The default dashboard is the exported sysmon layout with a single system-monitor card for CPU, memory, disk, network and GPU metrics, plus weather widgets. The template notes that Dux Calendar has no dashboard view yet, so a calendar dashboard tab remains open work.

The control center combines quick tiles and a widget grid. The template page uses an eight-column grid (kept fixed because the layout is authored for eight columns), multi-page tiles, visible row count, docked or sheet edit layout, and per-widget fields. It exposes the user, battery, disk, quick tiles and other widget configuration through the grid editor.

## Application menu

The Ojuny menu is the Nix-managed application menu supplied by the `dankMenu` plugin. `SUPER+X` and `SUPER+Escape` toggle it by default. The template's Ojuny menu page chooses whether `SUPER+X` opens the Ojuny application menu or the Quick Links menu (`winmenu`), and edits the structured menu tree.

Menu rows use a Run Command row with `checked` for a toggle. Patches and other modules add entries through `desktop.ojuny.dankMenu.extraEntries.<id>`. The generator merges extras over `desktop.ojuny.dankMenu.menu` with `lib.recursiveUpdate`, so an extra can add a section or a child without editing the base tree. The settings editor reads and writes only `desktop.ojuny.dankMenu.menu`; extras do not appear in the editor and a GUI save does not remove them. A top-level row with `provider = "apps"` keeps no children because the apps provider generates its own submenu.

## Notifications

Dux Modular Shell owns notification popups and history. The template's Notifications page defaults to top-right popups, a 400 ms animation, compact mode on, overlay layer on, timeout bar on, focused-monitor only, summary font 16, body font 10, duplicate suppression and foreground layers on. Normal and low timeouts are 5000 ms; critical timeout is 0 (never). Do not disturb while screen sharing and allowing critical notifications through DND are both on. Privacy mode is off. History is on with seven-day retention, 50 entries, and low, normal and critical saved by default. Per-app and per-content rules are an advanced raw field.

The template page also offers KAlarm as an optional reminder app, off by default. Nix seeds no KAlarm alarms; date, time and recurring notices are created inside KAlarm. Battery alerts remain on the Power page, and weather is described as a KAlarm command alarm.

## Clipboard

Clipboard history is supplied by the shell plus `wl-clip-persist`, `wl-paste` and `cliphist`, started from Mango `exec_once`. The template Clipboard page defaults to history enabled, persistence across reboots on, clearing at startup on, automatic clearing after one day, a history size of 25 entries, a maximum entry size of about 5 MiB, 25 pinned entries, click-to-paste and enter-to-paste off, compact size, and pinned, edit and delete as the visible entry actions. The clipboard master switch, type filter and overlay options are also exposed. Settings are written to `clsettings.json` in the generated Dux tree.

`SUPER+V` invokes the clipboard paste helper. The template installs `ojuny-clipboard-doctor`, which prints the session type, clipboard owners, Wayland and X11 previews, cliphist state, running VSCodium and Ghostty processes and their protocol. Run it once per copy direction and once per start order before changing the autostart clipboard commands.

## On-screen display and screenshots

The on-screen display is enabled through shell settings. Its position defaults to bottom-center, with the always-show-value option on. The template OSD page exposes position, value display and event toggles for volume, media volume, media playback, brightness, idle inhibitor, microphone mute, microphone volume, Caps Lock, power profile, audio output switch and workspace switch. Several of those have apply commands; changes such as position and always-show-value are part of the generated settings.

Screenshots use the shell's screenshot service. The template Screenshots page defaults to screenshot editing and annotation on, with OCR on for English. The common bind mode holds the capture keys listed in [Keybinds](keybinds.md), including region, focused-window and full-screen capture, annotated capture, OCR text capture, QR scanning and scroll capture. Annotation, OCR and capture commands rely on the template's helper scripts and installed packages such as Tesseract.

## Sounds

System sound effects are enabled by default. The shell plays its bundled cues unless the template's "Use system sound theme" switch is turned on; when that switch is on, the template Audio page installs and selects the freedesktop sound theme under `/run/current-system/sw/share/sounds`. Login sound is off by default. New notification, volume change and charger plugged-in sounds are on, and muting sound effects during media playback is on. Advanced audio controls include virtual device visibility, the visualizer, volume step, lyrics providers and scrolling long media titles.

## Lock screen, screensaver and night light

The lock screen is provided by the shell. Defaults include lock at startup off, lock before suspend off, powering off displays on lock off, and `loginctl` lock integration on. The lock surface uses widget instances for clock, date, authentication, notifications, status and power, with weather and profile image shown and power actions hidden by default. Fingerprint and U2F security-key authentication are optional and off by default; the template lock page also controls attempts, security-key mode and shortcut, inactive display colour and lock-screen video screensaver options.

A separate optional ASCII screensaver can run before the DMS lock screen. It is off by default. When enabled, the template Screensaver page controls the idle delay (120 seconds by default), the terminal command prefix (`foot --app-id=org.ojuny.screensaver` by default) and the command, which defaults to `cmatrix -b`. The delay must be lower than the DMS lock timeout.

Night light is controlled through Dux session settings. The template Night light page defaults to night mode off, automatic night mode off, fixed-time schedule from 18:00 to 06:00, a 60-minute transition, 4500 K night temperature and 6500 K day temperature, pausing in fullscreen off, and an empty excluded-application list. Location mode and IP location are optional. The template Display page also exposes panel gamma and contrast through `dms ipc call night`, which requires DMS API v34 or newer.

## Splash, on-screen keyboard and wallpaper

The login splash defaults to enabled and is described under [The session](session.md).

The on-screen keyboard is `wvkbd`, installed and enabled from the template Accessibility page and off by default. It types through the wlroots virtual-keyboard and input-method protocols and is themed with the Stylix palette. The template controls auto-show on text fields, auto-show application ids and title substrings, maximum width, tray toggle, portrait and landscape heights, corner rounding and label size. `SUPER+Alt+O` toggles the keyboard. The tray icon is a StatusNotifierItem process, so no XEmbed proxy is installed. Auto-show uses `--auto` and text-input-v3; terminals never trigger it and GTK applications depend on their input-method path, so use the keybind or the tray there. The focused fork of wvkbd adds working pointer and touch input and keeps the signal controls for hiding, showing and toggling the keyboard.

Stylix supplies the palette, polarity, fonts, icons, cursor and popup opacity when enabled. Wallpaper can be a generated preset (`default`, `floyd`, `stripes`, `waves`, `abstract`, `retro`, `logo` or `city`), a custom image, or files from a user directory; the theme page can also enable cycling with interval or time mode, random order and a transition. Generated presets are drawn with the active Stylix palette.

## Limits

- The settings coverage ledger records controls, not runtime verification. No build or session has been recorded as tested for the template.
- Some surface settings apply immediately through shell IPC and others only after a rebuild and shell restart. Check the specific page.
- The ASCII screensaver needs a terminal command that exists in the session and its idle delay must stay below the lock timeout.
- Night light schedules and location modes depend on accurate system time and, for location mode, location data.
- Dux Calendar has no dashboard view yet.
- On-screen keyboard auto-show does not cover every client; terminals need the keybind, tray or trigger list.
- The splash requires Wayland layer-shell support, and its static frame remains if EGL is unavailable.
- Screenshot annotation and OCR require the template's helper packages and the configured OCR language packs.
- Wallpaper cycling state is kept in the writable DMS session copy, so it survives session replacement while the generated session settings have not changed.

## Sources

- [ojuny-desktop option reference](https://github.com/ojuny-project/ojuny-desktop/blob/main/options.md)
- [ojuny-desktop design](https://github.com/ojuny-project/ojuny-desktop/blob/main/DESIGN.md)
- [Dux settings coverage](https://github.com/ojuny-project/ojuny-template/blob/main/docs/dux-settings-coverage.md)
- [Template settings menu](https://github.com/ojuny-project/ojuny-template/blob/main/docs/02-settings-menu.md)
- [Template accessibility page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/07-system/08-accessibility.nix)
- [Template screenshot page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/05-applications/07-screenshot.nix)
- [Template lock page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/07-system/06-lock.nix)
- [Template night light page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/03-desktop/12-nightlight.nix)
- [ojuny-login-splash README](https://github.com/ojuny-project/ojuny-login-splash#readme)
- [wvkbd fork README](https://github.com/ojuny-project/wvkbd#readme)
