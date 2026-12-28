# Windows and workspaces

> Status: implemented in source, untested end to end. Layouts, rules, snapping, scratchpads and overview settings are described from the template modules and `ojuny-desktop` at commit `34462aa`.

## What this covers

How MangoWM tiles windows, the available layouts and how to choose a default or per-workspace layout, tags and the special workspace, scratchpads and the quake console, window rules, the `ojuny-snap` zones, monitors and outputs, and the overview modes. Keybindings for these actions are listed in [Keybinds](keybinds.md).

## Layouts

MangoWM tiles windows. The template's default layout is `tile`, a master area plus a stack. The Workspaces page chooses the default layout and per-workspace overrides from `tile`, `dwindle`, `scroller`, `monocle`, `deck`, `grid`, `fair`, `vertical_scroller`, `vertical_tile`, `vertical_fair`, `vertical_grid`, `vertical_deck`, `right_tile` and `center_tile`.

`ojuny-desktop` defaults the tag rule for tag 0 to `dwindle`; the template supplies its own default layout and per-workspace rows, including tag 0 (the special workspace) set to `monocle`. Per-workspace rows have a `tag` (0 for the special workspace, or a number up to the tag count), a display-only `note`, an optional `monitor_name` to pin the layout to one output, and a `layout`. Rows apply in table order after the default wildcard rule, so a specific tag overrides the wildcard.

### Master and stack

The Master layout page exposes whether a new window becomes master (on by default), the master factor (0.65), master count (1), whether the master spreads when there is no stack, and whether it centres with a single stack window. The template stores these Mango booleans as switches and writes the 0/1 values back into the Mango global settings.

### Dwindle

The Dwindle page exposes split ratio (0.5), split axis from cursor (off), horizontal split position (`right`), vertical split position (`below`), preserving the sibling split on close (on), two-zone drop preview (off) and manual split mode (off).

### Scroller

The Scroller page exposes side structs (20 px), default proportion (0.8), single-window proportion (1.0), always-centre focused window (off), centre when off-screen (off), allow overspread (on), ignore proportion for a single window (on), edge pointer focus (on), the pointer speed floor (0.5) and the proportion presets (`0.4`, `0.5`, `0.8`, `1.0`).

### Monocle and deck

The Monocle and deck page exposes tabbed monocle (on), no border, no gaps, no corner radius, tabbed deck (on), right-click closes a tab (off), and the title message bar height, gap, decoration, padding and font. The title message bar stays on this page.

### Overflow layout

The template Workspaces page includes an optional overflow layout daemon. It is off by default. When enabled, it switches the active workspace to a chosen layout once the workspace holds at least the configured number of tiled windows (4 by default) and restores the previous layout when the count drops below it. Floating windows are not counted. Upstream Mango has no watch that fires only on window spawn and close, so the daemon streams `mmsg watch all-tags` through `uniq`; a focus-only event produces an identical line and is dropped before JSON parsing or IPC.

## Tags and workspaces

Workspaces and tags are the same concept in MangoWM. A window can sit on more than one tag, and more than one tag can be visible at once. The tag count defaults to 10. `SUPER+1` through `SUPER+0` use the `comboview` dispatcher and switch to that workspace, with a hold for multi-tag selection. `SUPER+Shift+1` through `SUPER+Shift+0` move the window to a workspace silently. `SUPER+Left/Right` and `SUPER+Up/Down` move to the previous or next workspace.

The template Workspaces page also exposes gathering occupied tags (on), sharing the scratchpad across monitors (on), a hidden tag-carousel switch (off), the default layout and per-workspace layout table.

Tag 0 is the special workspace. `SUPER+T` moves the focused window into or out of it; `SUPER+Alt+Space` toggles it. The Special workspace group on the Workspaces page controls background dim (0.5) and the inner and outer gaps (5 px inner, 30 px outer by default).

## Scratchpads and quake console

The quake-style scratchpad is enabled by default in the template, bound to `SUPER+grave`, with a width ratio of 0.7 and a height ratio of 0.55. It uses its own width, height, top offset and overlay placement above the bar.

Additional named scratchpads are a keyed table on the Workspaces page. Each row has a stable key and fields for `enable`, `appId`, `title`, `command` and `chord` (`MOD+KEY`). Set `appId`, `title` or both to identify the window; an empty field is sent to Mango as `none`. The command must launch the application with that class or title, and must not contain commas because bind arguments and rule fields are comma-separated. A named scratchpad opens on the tag that is active when it is toggled; Mango has no per-tag pinning. Named scratchpads use the global scratchpad ratios and stay below the bar. `single_scratchpad` (off by default) hides the normal scratchpad and every other named scratchpad when one is shown.

## Window rules

Rules are structured Nix values under `desktop.ojuny.mango.rules` and the template's Window management page exposes them as raw tables. Defaults include a `foot` rule with focused and unfocused opacity 0.7 and a `Floating-Menu` rule that makes a 0.6 by 0.6 floating window. The template adds a floating rule for `org.ojuny.Welcome` at 1200 by 850 and keeps `foot`.

The layer rule table defaults to one entry for namespace `ojuny-login-splash` with no animation, no blur and no shadow. Rules are edited in Nix, not from a runtime tool.

## Window snapping

`SUPER+H` runs `ojuny-snap`. The command reads the focused monitor and pointer position, then treats the monitor as nine zones: four edge bands, four corner bands and the centre. Each edge and corner band is `desktop.ojuny.mango.snap.range` pixels wide, 150 by default.

- A tiled focused window is floated on the first press.
- A floating window is unfloated when the pointer is in the centre zone.
- Otherwise the floating window is moved and resized into the matching half or quarter: top and bottom edges use halves, left and right edges use vertical halves, and corners use quarters.

The insets define a usable rectangle: `leftInset` 3, `rightInset` 3, `topInset` 45 (usually the bar height) and `bottomInset` 5. `gap` (4 px) is the inner gap between the two columns and between the two rows. Edge halves span the full usable rectangle in one direction, and quadrants use one column and one row, so moving the bar to another side changes only that side's inset without distorting the zones.

The NixOS module writes the values to `/etc/ojuny/snap.conf`; Home Manager writes `~/.config/ojuny/snap.conf`. `ojuny-snap` sources the user file first and the system file second, so a rebuild applies to the next keypress without restarting the session. The script also runs standalone with built-in defaults. `movewin` and `resizewin` use global layout coordinates, so the script adds the monitor origin from `mmsg get monitor`. Mango currently parses a leading minus in `movewin` as a relative move, so for a negative target coordinate the script first dispatches `movewin,0,0` and then the target. That reset is a workaround for upstream coordinate parsing.

## Middle click and window actions

The default mouse binds let `SUPER+left-drag` move a window and `SUPER+right-drag` resize it. A middle click runs `ojuny-middle-click`, which applies a layout action and still passes the click through to the window. The default is maximize on a floating window and zoom on a tiled window. The template Keybinds page exposes those two actions as dropdowns (`maximize` or `none` for floating; `zoom`, `maximize` or `none` for tiling). A fullscreen window receives only the click.

## Monitors and outputs

Monitor rules are Nix values. A fresh template configuration defines generic `eDP-1` and `HDMI-A-1` rules so the first session is predictable. Replace them with the outputs the machine reports; the template does not prune stale output rows and Mango owns primary-output selection and the left-to-right fallback when no primary is configured.

The template Display page exposes monitor position, resolution and fractional refresh rates, scale, tearing, HDR depth and other monitor fields through the monitor editor. Tearing can be disabled, enabled or enabled for fullscreen only. HDR depth choices are default, 8-bit and 10-bit; HDR depth requires HDR in the monitor rule and the Vulkan renderer. The page also exposes XWayland scaling, panel gamma and contrast (through `dms ipc call night`, requiring DMS API v34 or newer), and auto rotation through `iio-sensor-proxy` with `wlr-randr`, which has no effect without an accelerometer. `SUPER+O` toggles the focused display and `SUPER+Shift+O` toggles all displays without sleeping them.

## Overview and switcher

`ALT+Tab` runs `ojuny-overview`, which dispatches the mode selected on the Overview page. The default mode is `overcircle`. Choices are `overview` (standard overview), `jumpmode` (jump labels), `workspaces` (workspace overview), `overcircle` and `switcher`.

- **Standard overview:** inner and outer gaps, optional hot corner at bottom-left (off by default), hot-corner size and fullscreen suppression.
- **Jump mode:** label alphabet and label decoration.
- **Overcircle:** scope `current` by default (or `all`), centre ratio 0.5.
- **Workspace overview:** occupied by default (also all, scroll_all, scroll_occupied), keep-seen tags, preview border, gap, drag threshold, horizontal or vertical scroll direction (vertical by default), scroll ratio, drag scroll speed and focused/unfocused dim opacity.
- **Switcher:** scope `all_tag` by default (also `current` and `all`).

The Mango defaults video of the workspace overview is described by the template as streaming non-empty tags and allowing windows to be dragged between them.

## Monitor and layout limits

- Generic `eDP-1` and `HDMI-A-1` monitor rules are starting points only; review them against your outputs.
- Per-workspace layout rows apply in order; a specific tag overrides the wildcard, but layout support depends on the MangoWM build.
- Overflow switching is heuristic and ignores floating windows. Upstream Mango lacks a spawn/close-only watch, so the daemon filters streamed lines to avoid extra work.
- Named scratchpad commands cannot contain commas, and named scratchpads have no per-tag pinning.
- `ojuny-snap` uses screen zones and insets. A bar on another side needs the matching inset; negative absolute coordinates depend on the documented workaround.
- Gamma and contrast apply commands need DMS API v34 or newer. HDR depth and tearing need a compatible renderer and monitor rule.
- No layout or dragging behavior has been recorded end to end.

## Sources

- [Default MangoWM configuration](https://github.com/ojuny-project/ojuny-desktop/blob/main/lib/defaults/mango.nix)
- [ojuny-desktop design](https://github.com/ojuny-project/ojuny-desktop/blob/main/DESIGN.md)
- [Template settings menu](https://github.com/ojuny-project/ojuny-template/blob/main/docs/02-settings-menu.md)
- [Template workspaces page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/03-desktop/06-mangoworkspaces.nix)
- [Template master layout page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/03-desktop/03-mangomaster.nix)
- [Template overview page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/03-desktop/06-overview.nix)
- [Template display page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/02-core/01-display.nix)
