# Keybinds

> Status: implemented in source, untested end to end. Defaults are taken from `ojuny-desktop/lib/defaults/mango.nix` at commit `34462aa` and the template bind, gesture and accessibility pages.

## What this covers

How the keybind model works, the default key, mouse, axis and trackpad gesture bindings, the alternate key modes, how the cheatsheet is generated, and how to change a bind. The keybind menu in the running session reads the same definitions as MangoWM. The menu lists every bind; this page gives the shape and the most useful defaults.

## Model and cheatsheet

Binds live under `desktop.ojuny.mango.binds.<mode>.<name>` and the parallel `mousebind`, `axisbind` and `gesturebind` groups, plus `switchbind` for fold and unfold actions. Each bind has:

```nix
{
  modifier = [ "SUPER" ];
  keys = [ "K" ];
  dispatcher = "spawn";
  args = "dms ipc call keybinds open binds";
  description = "Show Keybinds";
  group = "System";
  subcat = "Common";
}
```

`group` is the top-level category in the keybind cheatsheet (default `Other`) and `subcat` sorts within it. `modifier`, `keys` and `args` are lists or strings as accepted by the Mango schema. A bind in the `common` mode is always active, including while another mode is set.

The cheatsheet JSON is generated at build time from the same bind groups and installed in the Dux config tree as `cheatsheets/binds.json`; link placement is described under [Configuration](configuration.md). Editing a bind therefore means editing the module and rebuilding; there is no separate cheatsheet to keep in sync. `ojuny keybinds count` reports the full bind total and the cheatsheet is a grouped view of it. The template Keybinds page provides keybind editors, and template pages such as Screenshots and Accessibility add their binds to `desktop.ojuny.mango.binds.common`.

## Keybinds worth knowing

`SUPER+K` opens the searchable keybind menu. It is the fastest way to find a bind, because the menu is grouped by the same `group` and `subcat` fields.

`SUPER+BackSpace` returns to the default key mode. Three alternate modes are entered from the common mode:

- `SUPER+F1` enters movement mode. `W`, `A`, `S` and `D` exchange or move the focused window in a direction; `1` through `0` send it to that workspace.
- `SUPER+F2` enters groups mode. The template group binds join and manage window groups, and `1` through `0` toggle workspace visibility. `SUPER+Z` leaves a group.
- `SUPER+F3` enters resize mode. `W`, `A`, `S` and `D` resize the focused window.

Movement, groups and resize modes bind bare keys with no modifier while they are active. `SUPER+BackSpace` or another mode switch exits them; the template also exposes the group and movement bind groups on the Keybinds page.

## Common binds

These defaults are in the always-active `common` mode.

| Keys | Action |
| --- | --- |
| `SUPER+R` | Reload the Mango configuration |
| `SUPER+K` | Open the keybind cheatsheet |
| `SUPER+Shift+Escape` | Quit Mango |
| `ALT+Tab` | Toggle or cycle the configured overview |
| `SUPER+Return`, `SUPER+Tab` | Open the terminal, `ojuny-ghostty` |
| `SUPER+B` | Open the browser |
| `SUPER+E` | Open the file manager |
| `SUPER+Space` | Toggle the launcher |
| `SUPER+X`, `SUPER+Escape` | Toggle the Ojuny menu |
| `SUPER+Q` | Close the focused client |
| `SUPER+F` | Toggle maximize |
| `SUPER+F11` | Toggle fullscreen |
| `SUPER+V` | Paste using the clipboard helper |
| `SUPER+H` | Float, unfloat or snap the focused window with `ojuny-snap` |
| `SUPER+T` | Move the window into or out of the special workspace |
| `SUPER+Alt+Space` | Toggle the special workspace |
| `SUPER+Z` | Leave a group |
| `Print` | Selection screenshot with `dms screenshot` |
| `SUPER+Print` | Focused-window screenshot |
| `ALT+Print` | Full-screen screenshot |

The template Screenshots page adds `SUPER+Alt+Print` for the screenshot menu, `SUPER+Shift+Print` for annotate region, `SUPER+Shift+Ctrl+Print` for annotate window, `SUPER+Shift+T` for OCR text capture, `SUPER+Alt+Q` for QR scanning and `SUPER+Shift+X` for scroll capture.

The template Accessibility page adds `SUPER+Alt+S` to toggle Orca, `SUPER+Alt+O` to toggle the wvkbd on-screen keyboard and `SUPER+Alt+M` to toggle mouse mode. Mouse mode binds `WASD` and the arrow keys to move the pointer by 15 pixels, `Space` to left click, `Return` to right click, `BackSpace` to middle click, `Page_Up` and `Page_Down` to scroll, and `Escape` to exit. The template Input page notes `SUPER+Alt+K` for switching XKB layouts when the layout is a comma-separated list such as `us,de`.

## Default mode

In the default mode:

- `SUPER+W/A/S/D` focus the window in that direction.
- `SUPER+Shift+W/A/S/D` move the window in that direction.
- `SUPER+1` through `SUPER+0` switch workspace with `comboview`; holding the key allows multi-tag selection.
- `SUPER+Shift+1` through `SUPER+Shift+0` move the focused window to that workspace.
- `SUPER+Left/Right` and `SUPER+Up/Down` move to the previous or next workspace.

The template Keybinds page maps the quake console bind (`SUPER+grave` by default) and named scratchpads from the Workspaces page, the middle-click actions, and the display toggles (`SUPER+O` focused, `SUPER+Shift+O` all, without sleeping) from their own groups.

## Mouse, axis and gestures

Mouse button binds use the same structure. In the default mode:

- `SUPER+left button` drags to move a window.
- `SUPER+right button` drags to resize a window.
- Middle button runs `ojuny-middle-click`. The default maximizes a floating window or zooms a tiled window, then passes the click through. The template Keybinds page configures the floating and tiling actions (`maximize` or `none`; `zoom`, `maximize` or `none`). A fullscreen window receives only the click.

Axis binds respond to scroll direction. The defaults bind `SUPER+scroll up` to the previous view with a client and `SUPER+scroll down` to the next view with a client.

Trackpad gestures are bound in `gesturebind` and are trackpad-only. The template Gestures page defaults:

- 3-finger left swipe: next workspace (`viewtoright`).
- 3-finger right swipe: previous workspace (`viewtoleft`).
- 3-finger down swipe: toggle the launcher.
- 3-finger up swipe: toggle the Ojuny menu.
- 3-finger and 4-finger pinch in and out: `ojuny-pinchcontrol in|out 3|4`.
- 4-finger swipes and 4-finger overview toggles: off by default.

Swipe tuning on the same page defaults to live gesture transitions on, minimum swipe threshold 1, swipe distance 300 px, cancel ratio 0.5 and force-commit speed 10 px. The Mango global input settings also include tap-to-click, tap-and-drag, natural scrolling, acceleration profiles, disable-while-typing, touch enablement and touch mouse emulation.

## Changing a bind

Edit the bind in the template module or with the Keybinds page, then save and rebuild with `sudo ojuny rebuild`. Apply, shell restart and compositor reload behavior is under [Configuration](configuration.md); rebuild modes are owned by the Build and rebuild page in the cli module.

Mango can reload its configuration with `SUPER+R` when the generated `ojuny.toml` changes; activation and restart behavior is under [Configuration](configuration.md). Runtime changes to other settings can be undone by a reload or rebuild.

Some binds depend on packages and wrappers installed by the template, such as `ojuny-ghostty`, `dfiles`, `ojuny-snap`, `ojuny-middle-click`, `ojuny-overview`, `ojuny-pinchcontrol` and the screenshot helpers. A bind that fails after editing usually points at a command that is not on the session `PATH`.

## Limits

- The cheatsheet is generated from the same definitions, so it cannot drift from the bind tables, but the running shell only sees the generated configuration after activation and restart.
- Bind conflicts are resolved by MangoWM and the focused client; `allow_shortcuts_inhibit` lets clients inhibit shortcuts when enabled.
- Gestures require a trackpad and are not mouse binds. Pinch gestures call helper scripts and are not native zoom in every application.
- Screenshot and accessibility helper commands only work when the corresponding template packages are enabled.
- Mouse mode moves the pointer in fixed 15-pixel steps through `ydotool`; edit the bind commands to change speed.
- Keybind behavior has not been recorded in a live tested session.

## Sources

- [Default MangoWM binds](https://github.com/ojuny-project/ojuny-desktop/blob/main/lib/defaults/mango.nix)
- [ojuny-desktop option reference](https://github.com/ojuny-project/ojuny-desktop/blob/main/options.md)
- [Template Keybinds page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/02-core/03-binds.nix)
- [Template Gestures page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/02-core/04-gestures.nix)
- [Template Accessibility page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/07-system/08-accessibility.nix)
- [Template screenshot page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/05-applications/07-screenshot.nix)
