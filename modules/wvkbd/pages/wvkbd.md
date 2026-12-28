# wvkbd

> Status: implemented fork. The Ojuny fork adds working pointer and touch input, an auto-state file and a NixOS module. The template exposes it through the accessibility settings and a systemd user service.

## What this covers

`wvkbd` is a compact on-screen keyboard for wlroots Wayland compositors, written in C. The Ojuny fork keeps the upstream keyboard and adds reliable pointer and touch input and an Ojuny NixOS module. It types through the wlroots virtual-keyboard and input-method protocols and is themed from the Stylix palette when enabled through the template.

This page covers layouts, command line options, signals, pointer and touch behavior, focus-based auto show and hide, the Ojuny module and template options, and limits.

## Layouts and build

The upstream default layout set is `mobintl` (mobile international), aimed at phones and tablets. It includes international layouts such as cyrillic, arabic, persian, greek and georgian. The other built-in set is `deskintl` (desktop international), aimed at desktops, laptops and larger tablets with a US-International English layout.

```sh
make                        # builds wvkbd-mobintl
make LAYOUT=deskintl        # builds wvkbd-deskintl
make LAYOUT=yourlayout      # builds wvkbd-yourlayout
```

A custom layout copies `config.mobintl.h`, `layout.mobintl.h` and `keymap.mobintl.h` (or the `deskintl` files) and edits them. Developer packages are cairo, pango, wayland-client and xkbcommon; scdoc generates the man page.

The Ojuny flake builds the fork as package `wvkbd-ojuny` version `0.21-ojuny`, supporting `x86_64-linux` and `aarch64-linux`. It overrides the nixpkgs `wvkbd` package with this fork's source and no downstream patches. The installed binary is `wvkbd-mobintl`; the Ojuny module starts that binary. The flake also exposes `nixosModules.default` and a `trigger-script` check that evaluates the trigger service.

## Command line options

```text
wvkbd-mobintl [OPTIONS]...
wvkbd-deskintl [OPTIONS]...
```

Layout and geometry:

- `-l LAYERS`: comma-separated ordered list of layers in portrait mode.
- `--landscape-layers LAYERS`: comma-separated ordered list of layers in landscape mode.
- `--list-layers`: print all available layers.
- `-H PIXELS`: keyboard height in portrait mode.
- `-L PIXELS`: keyboard height in landscape mode.
- `--dock left|right|full`: dock the keyboard to a side for one-handed use; default is full.
- `--ratio FLOAT`: width ratio when docked, from 0.3 to 1.0, default 0.68.
- `--width PIXELS`: explicit custom width.
- `--max-width PIXELS`: cap width and center the keyboard below that width.
- `--corner-radius PIXELS`: corner radius of the keyboard window.
- `--non-exclusive`: allow the keyboard to overlap windows instead of requesting an exclusive layer zone.
- `--wayland-layer background|bottom|top|overlay`: layer-shell position.

Visibility and feedback:

- `--hidden`: start hidden; send `SIGUSR2` to show.
- `--no-popup`: disable the magnified key popup while a key is held.
- `--no-highlight`: do not highlight a pressed key.
- `--no-feedback`: shorthand for `--no-popup` and `--no-highlight`.
- `--auto`: show and hide automatically from input-method focus. Requires a compositor implementing `zwp_input_method_v2`.
- `--auto-state PATH`: write `1` or `0` while auto mode shows or hides the keyboard.

Appearance:

- `--fn FONT`: font and size, for example `DejaVu Sans 20`.
- `--alpha VALUE`: alpha for all colors, 0 to 255.
- `--bg-alpha VALUE`: independent baseplate alpha, 0 to 255.
- `--bg`, `--fg`, `--fg-sp`, `--press`, `--press-sp`, `--swipe`, `--swipe-sp`, `--text`, `--text-sp`, `--text-press`, `--text-press-sp`, `--text-swipe`, `--text-swipe-sp`: colors as `rrggbb` or `rrggbbaa`.

Other options:

- `-o`: print pressed keys to standard output for feedback tools such as clickclack.
- `-O`: print keys swiped over to standard output for swipe-typing tools such as swipeGuess.
- `--double-space-period`: double-tap space to insert a period and space.
- `-D`: debug mode.
- `-v` or `--version`, `-h` or `--help`.

The man page notes that `--no-popup` and `--no-highlight` are useful on lock screens for privacy.

## Signals and layers

Send signals to the running process to control visibility without restarting it:

- `SIGUSR1`: hide the keyboard.
- `SIGUSR2`: show the keyboard.
- `SIGRTMIN`: toggle visibility.

The small keyboard key at the bottom left switches between layouts and layers; pressing shift with it iterates backward. The `-l` and `--landscape-layers` options limit and order the layers available in each orientation. Automatic portrait and landscape detection switches layouts when orientation changes.

The Compose button (`Cmp`) in the mobile layout works with another key to open variants, similar to long press on other keyboards. `Cmp` plus a letter shows diacritics, `Cmp` plus `.` shows more punctuation, `Cmp` plus `-` or `,` shows mathematical symbols, `Cmp` plus quote or digits shows brackets and quotes, and `Cmp` plus `q` shows emoji. `Cmp` plus space, the keyboard key, or `Abc` opens a layout index that jumps to any layout by name, even one not in the active layer list. Holding a key repeats it like a physical keyboard; there is no long-press notion.

## Pointer and touch input

The Ojuny fork adds pointer and touch input handlers to the keyboard surface:

- Pointer enter and leave track the pointer position and reset it on leave.
- Pointer motion updates the position; while a button is held it calls into key motion so dragging across keys can swipe.
- Pointer press finds the key under the pointer, unpresses the previous key and presses the new one. Release unpresses and releases it. Pressing outside a key cancels a pending Compose state.
- Pointer wheel axis advances or reverses layers.
- Touch down, up, motion and cancel map press, release, drag and cancel to the same key handling.

Keys are only handled after the layer surface has been configured, and touch handlers ignore input before that point. Visual feedback draws pressed and swiped states using the configured color scheme.

## Ojuny NixOS module

The fork exposes `services.ojuny-wvkbd`:

| Option | Type and default | Meaning |
| --- | --- | --- |
| `enable` | bool, off | Install and run the Ojuny wvkbd service. |
| `auto` | bool, `false` | Show when a text field takes focus and hide when focus leaves. Requires `zwp_input_method_v2` and a client using `text-input-v3`. |
| `portraitHeight` | positive int, `300` | Keyboard height in portrait orientation, in pixels. |
| `landscapeHeight` | positive int, `200` | Keyboard height in landscape orientation, in pixels. |
| `rounding` | unsigned int, `12` | Key corner radius in pixels. |
| `fontSize` | positive int, `20` | Key label size in points. |
| `fontFamily` | string, `sans-serif` | Font family for key labels. |
| `colors` | attrset, `{ }` | Named palette colors with a `hex` field, mapped to wvkbd color flags. |
| `target` | string, `graphical-session.target` | Systemd user target that starts the keyboard. |
| `maxWidth` | unsigned int, `0` | Maximum keyboard width in pixels; 0 uses the output width. |
| `triggerApps` | list of strings, `[ ]` | Application ids that show the keyboard when focused. |
| `triggerTitles` | list of strings, `[ ]` | Title substrings that show the keyboard when focused. |
| `focusCommand` | string, `mmsg watch focusing-client \| jq -r '[.appid, .title] \| @tsv'` | Command that streams focused app id and title as tab-separated lines. |

The module installs the package into `environment.systemPackages` and creates two user services. `ojuny-osk.service` runs the `ojuny-osk-run` wrapper, which builds the argument list with `--hidden`, `--no-popup`, `-H`, `-L`, `-R`, `--wayland-layer top`, `--fn`, optional `--max-width`, palette colors when `colors` is non-empty, and `--auto-state ${XDG_RUNTIME_DIR:-/tmp}/ojuny-osk-auto`. It appends `--auto` when `OJUNY_OSK_AUTO` is not `0`; the environment variable defaults to `cfg.auto`. The service is part of and wanted by `target`, with `Type=exec`, `Restart=on-failure` and `RestartSec=1`.

`ojuny-osk-trigger.service` is created only when `triggerApps` or `triggerTitles` is non-empty. It runs the trigger wrapper, which reads the focus command's tab-separated output, checks `OJUNY_OSK_AUTO` from the user systemd environment, starts `ojuny-osk.service` if needed, sends `SIGUSR2` to its main process when a matching app or title gains focus, and sends `SIGUSR1` when focus leaves, unless the auto-state file still reports that a text field is focused.

The module maps palette colors as follows:

- `--bg`: `defaultBackground` with alpha `cc`
- `--fg`: `lighterBackground` with alpha `ff`
- `--fg-sp`: `selectionBackground` with alpha `ff`
- `--press` and `--swipe`: `comments` with alpha `ff`
- `--press-sp` and `--swipe-sp`: `darkForeground` with alpha `ff`
- `--text`: `defaultForeground` with alpha `ff`
- `--text-sp`: `functions` with alpha `ff`
- `--text-press` and `--text-press-sp`: `defaultBackground` with alpha `ff`

## Template integration

The Ojuny template imports this fork and maps the Accessibility page options to `services.ojuny-wvkbd`:

- `ojuny.accessibility.onScreenKeyboard.enable`, default false.
- `ojuny.accessibility.onScreenKeyboard.auto`, default false.
- `triggerApps` and `triggerTitles`, default empty.
- `maxWidth`, default 1200 in the template.
- `tray`, default true; shows a StatusNotifierItem tray icon that toggles the keyboard on left click and opens a menu on right click.
- `portraitHeight` 300, `landscapeHeight` 200, `rounding` 12 and `fontSize` 20.

The template provides a keyboard shortcut, Super+Alt+O, that starts or toggles wvkbd and reports when the keyboard is disabled. The tray icon also toggles it. The settings toggle for auto-popup sets `OJUNY_OSK_AUTO` in the user manager and restarts the OSK service; the Nix option remains the default for the next login.

`--auto` requires a client that enables `text-input-v3`. Terminals never trigger it, and GTK applications depend on their input-method path, so use Super+Alt+O, the tray, or `triggerApps`/`triggerTitles` for those clients. Apply template changes with `sudo ojuny rebuild`.

## Limits

- Requires a wlroots-compatible Wayland compositor with layer shell and virtual keyboard support. It is not an X11 keyboard.
- Automatic focus visibility requires `zwp_input_method_v2` from the compositor and `text-input-v3` from the client. Terminals and some GTK applications need the keybind, tray or trigger lists.
- The Ojuny flake builds the `mobintl` layout only as `wvkbd-mobintl`. Other layouts and custom layout sets require building from the upstream Makefile and wiring the resulting binary.
- The keyboard is deliberately a keyboard only. It has no haptic feedback, LED indicator or sound output; use `-o` or `-O` with an external tool if feedback is needed.
- There is no long-press modifier; holding a key repeats it. Compose is used for variants and emoji.
- Pointer and touch handling land after the layer surface is configured; input before configuration is ignored.
- The Ojuny fork package is based on upstream 0.21 with patches removed and the fork source substituted. Upstream README still lists input-method protocol robustness as an area needing work.

## Sources

- [wvkbd upstream README](https://github.com/jjsullivan5196/wvkbd#readme)
- [wvkbd man page](https://github.com/jjsullivan5196/wvkbd/blob/master/wvkbd.1.scd)
- [Ojuny wvkbd fork](https://github.com/ojuny-project/wvkbd)
- [Fork command line and input handlers](https://github.com/ojuny-project/wvkbd/blob/main/main.c)
- [Fork keyboard logic](https://github.com/ojuny-project/wvkbd/blob/main/keyboard.c)
- [Ojuny wvkbd NixOS module](https://github.com/ojuny-project/wvkbd/blob/main/nix/module.nix)
- [Ojuny template accessibility settings](https://github.com/ojuny-project/ojuny-template/blob/main/docs/02-settings-menu.md)
