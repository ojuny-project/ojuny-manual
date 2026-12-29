# Settings menu

> Status: implemented in the `nix-settings-gui` source. The window, Flake Inputs page, save path, rebuild flow and scanner rules are described from the code and its docs; no live session is recorded.

## What this covers

How to open the settings menu, read its panes and filters, edit the built-in Flake Inputs page, add a file or option, save, and run a rebuild. It also covers the rebuild command configuration and why a control can be missing. The annotation reference and the module shape rules are in [annotations.md](annotations.md).

## What the window is

`nix-settings-gui` turns annotated Nix modules into a settings window. It reads `@menu` and `@option` comments from the source and renders one control per annotated assignment. One file with a `@menu` header becomes one menu. A file without that header is skipped, which keeps generated hardware modules and other under-the-hood files out of the window.

The GUI edits the source text in place. It does not keep a second configuration store; save behavior is under Save, rebuild, and git sync.

## Open the window

Start `nix-settings-gui` from the application menu, or run:

```sh
ojuny settings
ojuny settings displays
```

The optional page argument becomes `--page`, which matches visible menus and the built-in Flake Inputs page. `ojuny settings --list` prints the discovered pages and files without opening the window.

There is one window per user session. A second launch raises the existing window and applies its `--page` value. `--view list` or `--view categories` selects the menu list or category grid for that launch and overrides the `view_mode` config setting.

On first start, choose the flake or configuration directory at the top of the window. Recent paths are remembered. When no path is configured, the GUI reads `/etc/ojuny/flake-path`, the projection of `ojuny.repoPath` in the installed system.

The scanner skips `flake.nix`, files whose names start with `_`, and hidden directories. A file that fails to parse is shown with an error and skipped.

`ojuny settings` is different from `ojuny raw-settings <page>`, which finds the first matching `@menu` module and opens it in `$VISUAL`, `$EDITOR`, or `nano`.

## Read the window

The left pane lists every menu the scanner found, grouped by the `@menu category` string verbatim and sorted by the `order` value. Category prefixes such as `02-Core` are shown as part of the heading.

The right pane shows the selected menu: its header, grouped controls, and an Advanced section. Controls marked `advanced` are folded into that section. A control marked `hidden` appears only while the Advanced toggle is on; a menu with `hidden = true` works the same way. Nested controls in a submodule obey the same flags.

Each control shows its label, helper details, an imported-from origin when it resolves to another module, and a marker when the staged value differs from the file. A control can also be reset to its default. Global search matches option paths, labels, and descriptions across every file and jumps to the matching menu and control.

The **Current system only** checkbox filters menus and controls to the selected host. The GUI matches the live hostname against `flake.nixosConfigurations.<host>` and filters by the modules reachable through transitive `imports`; the `@menu systems` override and `hosts/<host>/` fallback rules are on the `Menu and option annotations` page in this module. In all-settings mode every module and host is shown.

The category view (`view_mode = "categories"`, or `--view categories`) replaces the list and content pane with a tile grid. Home shows one tile per category, then Flake Inputs and Nix Settings GUI. Enter or a double click opens a tile; Back, Top, and All pages navigate the grid. A configured view change takes effect on the next start.

Option types, descriptions, defaults, and dropdown choices come from `nixd`. Without `nixd`, the app falls back to `nix eval --json`; options without type data render as `raw`.

## Built-in Flake Inputs page

The **Flake Inputs** sidebar entry edits the flake's `inputs` set. It handles both `inputs = { ... };` and dotted declarations such as `inputs.nixpkgs.url = ...;`. Each row shows the input name, its description or URL, and edit and delete actions. Existing description and follow declarations are preserved on save.

The exact `nixpkgs` input is not listed in that table. A separate nixpkgs card shows its source URL and the revision pinned in `flake.lock`, with Configure or Add nixpkgs. Configure can select a NixOS channel (`nixos-unstable`, release branches, and `-small` variants), a registry entry, or a flake location: GitHub, GitLab, SourceHut, Git, Mercurial, Path, Tarball, or File. The fields and live URL preview follow the selected type. Saving a changed URL does not rewrite `flake.lock`.

Remote-forge fields have a scan button. Scans do not run automatically; they run when pressed and report missing prerequisites inline. Channel discovery uses `git ls-remote` against `NixOS/nixpkgs`; forge scans use the GitHub or GitLab API through `curl`, optionally with `GITHUB_TOKEN` or `GITLAB_TOKEN`.

**Check for updates** reports progress for each input and can be cancelled. An input that exceeds its timeout is stopped, and failed or timed-out rows show the error inline.

A declared input that is missing from the flake produces a banner, an **Add N missing input(s)** action, and a warning icon on the sidebar and category grid. **Save & rebuild** refuses to save or rebuild while declared inputs are missing and opens Flake Inputs instead.

## Add a file or an option

**Add file** writes a new module with a generated `@menu` header. Choose a template kind (raw function, NixOS module, or home-manager module), a filename, and a target directory. A plain flake gets a reminder to add the module to its imports; a dendritic `import-tree` flake picks the file up without an import edit. The Kind dropdown also lists `_`-prefixed files in the flake's `templates/` directory that carry a `@template` header; choosing one prefills the filename and directory and asks for its placeholders.

**Add option** opens a picker of known option paths with autocomplete. After choosing a path, choose a widget and an initial value. The app writes the `@option` block and the assignment into the target file and reformats it. In all-settings mode it also asks which file or module receives the assignment.

## Save, rebuild, and git sync

Edits are staged in memory. Nothing is written until Save, and closing the window with staged edits prompts to save, discard, or cancel.

**Save** serializes every dirty control, collects per-file span patches, checks each result with `rnix`, formats with `nixfmt`, and writes atomically. If any file fails to parse, no file is written and an error appears. Files under `/nix/store` are never writable, and controls that resolve there refuse edits.

Some controls carry an `applyCommand`; directive semantics are on the `Menu and option annotations` page in this module. When the **Apply changes immediately** preference is enabled (it defaults to on), the command runs as the value changes. The file is still untouched until Save, so a runtime apply is lost on reboot. With the preference off, the change waits for save and rebuild. Most values are read at the next activation, not by the running shell.

**Save & rebuild** checks declared flake inputs first, then performs a full batched save. On success it spawns the configured terminal running the rebuild command with the flake root as working directory. It does not wait for the terminal to exit and does not manage privileges; if the save fails, the rebuild does not run. The terminal runs the rebuild command, then on success the environment reload command, then the splash stop sequence when enabled, and holds the terminal with **Press Enter to exit**.

With `auto_git_sync` enabled, opening a flake pulls its branch with `--ff-only` first; a failed pull is reported and the scan continues on local files. Save also fetches and checks the current branch against its upstream. A branch that is behind, diverged, has no upstream, or cannot be fetched stays saved but is not committed, and the reason is shown. Otherwise the commit message dialog opens and a normal push follows. The **Git sync** button runs the same flow on demand.

## Configure and rebuild commands

**Configure** edits the config file. The GUI merges system defaults from `/etc/nix-settings-gui/integration.json` with user overrides from `~/.config/nix-settings-gui/config.json`; the user file is written only when the Configure panel is saved.

| Key | Meaning |
| --- | --- |
| `flake_path` | Flake or config directory to open. |
| `terminal_command` | Terminal prefix used to spawn the rebuild. A `{cmd}` placeholder is replaced; otherwise the command is appended. With no terminal, the app runs `sh -c`. |
| `rebuild_command` | Command run inside the terminal. The app default is `ojuny rebuild`; the Ojuny template integration sets `sudo ojuny rebuild`. |
| `environment_reload_command` | Command run after a successful activation, before the terminal hold. |
| `show_splash_on_reload`, `splash_start_command`, `splash_end_command` | Optional login splash around the reload. |
| `expand_details_by_default` | Open helper descriptions and origins initially. |
| `live_apply` | Run each option's `applyCommand` as soon as it changes. |
| `auto_git_sync` | Pull on open and offer commit and push after Save. |
| `view_mode` | `list` or `categories`; applies on the next start. |

The Ojuny template writes these integration defaults to `/etc/nix-settings-gui/integration.json`; user overrides in `~/.config/nix-settings-gui/config.json` win:

| Option | Default |
| --- | --- |
| `showSplashOnReload` | `true` |
| `splashStartCmd` | `ojuny-login-splash-start` |
| `splashEndCmd` | `ojuny-login-splash-stop` |
| `rebuildCommand` | `sudo ojuny rebuild` |
| `reloadCommand` | `dms kill && mmsg dispatch spawn_shell,dms run` |
| `terminalCommand` | `ghostty -e zsh -c` |

Rebuilds started from the settings window use this configured command; CLI rebuild commands and boot/switch semantics are on the `Build and rebuild` page in the `cli` module.

## Why a control can be missing

A control is missing when the module does not match the annotation or scanner support rules. The binding rule, supported module shapes, examples and option-declaration rules are in [annotations.md](annotations.md).

## Verify

After Save, confirm the write reached the module and is formatted:

```sh
git -C ~/repos/nix-flake diff
```

Expected: the diff shows only the controls you changed, in the modules that declare them, already formatted. Use the path selected at the top of the window when it is not `~/repos/nix-flake`. A file that fails the parse check is left unchanged and the window shows the error.

## Limits

- The menu validates syntax, formatting, and control types. It does not evaluate the configuration, test boot, or guarantee that a change keeps the system healthy. Advanced and hidden options are outside that claim.
- A runtime change from `applyCommand` can be discarded by a reload or rebuild until you Save and rebuild.
- `/nix/store` paths are read-only; annotation, scanner and custom-widget limits are on the `Menu and option annotations` page in this module.
- `nixd` is optional. Without it, type and description data come from `nix eval`, and untyped options render as `raw`.
- No live window session, save, or rebuild is recorded for this manual page.

## Sources

- [nix-settings-gui usage](https://github.com/ojuny-project/nix-settings-gui/blob/main/docs/usage.md)
- [nix-settings-gui GUI design](https://github.com/ojuny-project/nix-settings-gui/blob/main/docs/gui-design.md)
- [nix-settings-gui comment syntax](https://github.com/ojuny-project/nix-settings-gui/blob/main/docs/comment-syntax.md)
- [nix-settings-gui NixOS module](https://github.com/ojuny-project/nix-settings-gui/blob/main/modules/nixos.nix)
- [Scanner source](https://github.com/ojuny-project/nix-settings-gui/blob/main/src/scan.rs)
- [Template settings menu taxonomy](https://github.com/ojuny-project/ojuny-template/blob/main/docs/02-settings-menu.md)
- [Template settings GUI limitations](https://github.com/ojuny-project/ojuny-template/blob/main/docs/05-settings-gui-limitations.md)
- [Template updates and integration defaults](https://github.com/ojuny-project/ojuny-template/blob/main/modules/02-core/10-updates.nix)
