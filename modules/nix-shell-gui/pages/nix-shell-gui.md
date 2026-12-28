# nix-shell-gui

> Status: untested. Version 0.1.0. The repository says the pytest suite covers classification, search parsing, store state, terminal command expansion, and launch state, but no manual run is recorded.

## What this covers

How `nix-shell-gui` loads and filters the nixpkgs package catalogue, how it decides between a GUI, TUI, or shell launch, how favourites, caches, logs, and terminal overrides are stored, and what the application deliberately does not manage. It does not describe installing a package permanently or building a profile.

## Enable it

The mainline Ojuny template enables the module from the **Nix settings** page. The **Tools** group has an **Install Nix Shell GUI** switch that sets `services.nix-shell-gui.enable = true`; the option defaults to `false`. The **System configuration** page also has an advanced **Binaries** group with **Shell GUI** and **Shell GUI release tag** controls for `auto`, `source`, `latest`, or `tag`. Rebuild with `sudo ojuny rebuild`.

The flake input is `nix-shell-gui`; the module is `inputs.nix-shell-gui.nixosModules.default`. Enabling the module adds the package to `environment.systemPackages`. For temporary execution from the flake:

```sh
nix run github:ojuny-project/nix-shell-gui
```

The window is titled `Nix App Store`. On first start the status line reads `Loading package index...`; after loading it shows a result count.

## Options and defaults

| Option | Type | Default | Purpose |
| --- | --- | --- | --- |
| `services.nix-shell-gui.enable` | boolean | `false` | Install the GTK application. |
| `services.nix-shell-gui.package` | package | the flake's `nix-shell-gui` package | Package that provides the executable. |

There are no other module options. Runtime preferences live in the user's config directory.

## Load the catalogue and browse

The application builds its catalogue with `nix search nixpkgs "" --json` and allows up to 180 seconds for the call. A previously saved catalogue in `~/.config/nix-shell-gui/catalog.json` is shown immediately when present while a fresh load runs in the background. If a refresh fails and a cache exists, the status line keeps the cached result count and reports the refresh error.

The search box filters the loaded catalogue by attribute path, package name, or description. Two checkboxes narrow the list:

- **Offline only** keeps packages marked available. Availability is computed by matching the package name against directory names in `/nix/store`, not by inspecting a full closure.
- **Favourites** keeps starred packages. Starred attribute paths are saved in `~/.config/nix-shell-gui/favourites.json`.

The computed availability cache is saved in `~/.config/nix-shell-gui/offline.json`. It is recomputed after catalogue load and periodically rechecked against the store.

Selecting a package shows its version, description, and detected launch mode. Pressing **Launch** starts the package according to that mode.

## Launch modes and terminal

The launch mode is a heuristic:

1. If the package's store path is already present and has a desktop file without `Terminal=true`, the mode is `gui`.
2. Otherwise the application inspects build input names from a `nix eval` of the package. Names matching GUI libraries (GTK, Qt, libadwaita, X11, SDL2, WebKitGTK, wxGTK, Electron, and similar) classify as `gui`; names matching `ncurses`, `pdcurse`, `termbox`, or `tvision` classify as `tui`.
3. Everything else is `cli`.

Launches use the configured nixpkgs flake reference `nixpkgs#<attr>`:

| Mode | Command | Window |
| --- | --- | --- |
| `gui` | `nix run nixpkgs#<attr>` | No terminal. |
| `tui` | `nix run nixpkgs#<attr>` | In a terminal window. |
| `cli` | `nix shell nixpkgs#<attr>` | In a terminal window, leaving an interactive shell. |

The default terminal templates are tried in order and the first executable found on `PATH` wins: `ghostty -e zsh -c {command_s}`, `kitty -- {command}`, `alacritty -e {command}`, `foot {command}`, and `xterm -e {command}`. If none is found, `ghostty` is kept as the fallback and the launch fails if it is unavailable.

To override the terminal, create `~/.config/nix-shell-gui/config.json`:

```json
{
  "terminal": ["kitty", "--", "{command}"]
}
```

`{command}` expands to the argument list; `{command_s}` expands to a single shell-quoted command string. The value must be a non-empty list of strings.

Launch state is shown in the status line with a spinner. Child output is written to `~/.config/nix-shell-gui/launch-<attr>.log`, with `/` in the attribute path replaced by `-`. There is no cancel control. After a launch exits, the store availability is rechecked after a delay.

## Security notes

The application runs as the invoking user and starts arbitrary packages from the configured `nixpkgs` flake reference without a sandbox or access control. Search queries are passed to `nix search` as arguments, and terminal commands are built from the nix command plus the terminal template rather than from the package description. The terminal override in `config.json` is user-controlled and is executed as the user; protect the config file accordingly.

The config directory is `~/.config/nix-shell-gui` from `Path.home()`, so it does not follow `XDG_CONFIG_HOME`. Logs and caches are plain files in that directory.

## Limits

- Classification is a heuristic. A package that opens a desktop file or links a GUI or TUI library in an unexpected way may launch in the wrong mode. A package may open the wrong launcher or a CLI package may expect arguments the empty `nix shell` does not supply.
- The catalogue comes from `nix search nixpkgs` and can be stale until the next successful load. Offline availability is name matching against `/nix/store` and does not prove the closure is present or complete.
- Launching requires network access unless the required store paths are already present. Nix evaluation can also need network or cache access.
- The application does not install, remove, or update packages, does not add packages to a persistent environment, does not manage channels, and does not provide access control.
- A missing terminal leaves TUI and CLI launches unrunnable. There is no cancel control for a running launch. Log files are not rotated.
- Only the nixpkgs flake reference is searched and launched; custom flakes and overlays are not supported.

## Sources

- [nix-shell-gui README](https://github.com/ojuny-project/nix-shell-gui/blob/main/README.md)
- [Generated options reference](https://github.com/ojuny-project/nix-shell-gui/blob/main/OPTIONS.md)
- [Catalogue search and parsing](https://github.com/ojuny-project/nix-shell-gui/blob/main/src/nix_shell_gui/search.py)
- [Store availability, caches, favourites, and logs](https://github.com/ojuny-project/nix-shell-gui/blob/main/src/nix_shell_gui/store.py)
- [Launch-mode classification](https://github.com/ojuny-project/nix-shell-gui/blob/main/src/nix_shell_gui/classify.py)
- [Terminal templates and spawn commands](https://github.com/ojuny-project/nix-shell-gui/blob/main/src/nix_shell_gui/terminal.py)
- [Window and launch state](https://github.com/ojuny-project/nix-shell-gui/blob/main/src/nix_shell_gui/app.py)
- [Template Nix settings page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/02-core/11-nixsettings.nix)
