# nix-regedit

> Status: implemented Rust GTK4/libadwaita application. The repository has scanner, editor, and nixd tests and a NixOS module; no end-to-end manual run is recorded in its documentation.

## What this covers

How `nix-regedit` finds flakes, what it scans, how values are edited and written, the module options and defaults, and the editing and safety limits. It does not evaluate the full configuration to discover options, add new bindings, or manage flake inputs.

## Enable it

The mainline Ojuny template enables the module from the **Nix settings** page. The **Tools** group has an **Install Nix Regedit** switch that sets `services.nix-regedit.enable = true`; the option defaults to `false`. The **System configuration** page also has an advanced **Binaries** group with **Registry editor** and **Registry editor release tag** controls for `auto`, `source`, `latest`, or `tag`. Rebuild with `sudo ojuny rebuild`.

The flake input is `nix-regedit`; the module is `inputs.nix-regedit.nixosModules.default`. Enabling it adds the package to `environment.systemPackages`. For temporary execution from the flake:

```sh
nix run github:ojuny-project/nix-regedit
```

## Options and defaults

| Option | Type | Default | Purpose |
| --- | --- | --- | --- |
| `services.nix-regedit.enable` | boolean | `false` | Install `nix-regedit` in the system environment. |
| `services.nix-regedit.package` | package | the flake's `nix-regedit` package | Package that provides the executable. |

The module installs only the package. It does not add a service or edit a flake.

## Find a flake and read the tree

Start `nix-regedit` from the application menu or a terminal. The flake selector scans `$HOME/repos` up to three levels deep and lists every directory containing a `flake.nix`. It skips hidden directories and `target`, `result`, `node_modules`, `.git`, and `.direnv`. The flake root is fixed to `$HOME/repos`; there is no path picker.

The left pane shows the namespaces found in the selected flake. The right pane shows the keys in the selected namespace, with a search field that filters configured keys by name or path. Selecting a folder navigates; double-clicking a key opens an edit dialog.

The dialog lists every source location found for that key, including a file, line, column, and imported origin when the record was merged from another output. Each source has an editor chosen from the value shape:

- `true` and `false` become a switch.
- Integers and floats become a spin button.
- String literals and other expressions become a text editor.
- List literals become an editable list with add and remove controls.
- Attribute sets, functions, and other expressions open in the text editor as raw source.

When `nixd` is available, the dialog asks it for hover information using an expression built from the selected flake path and target (`nixos:<name>`, `home:<name>`, `darwin:<name>`, or a module target). The parsed type can change the editor kind, and the description is shown when available. `nixd` runs as a child process with a 30 second watchdog. If `nixd` is missing or fails, the editor still uses the value shape found in the source.

Press **OK** to write changed sources. Sources that are unchanged or outside the flake root are skipped.

## What the scanner reads

The scan is static. It parses the flake's `.nix` files with `rnix`, excluding any file named `flake.nix`, files whose name starts with `_`, hidden directories, `result`, and `target`.

It records:

- Assignments inside `flake.modules.<kind>.<name>` module bodies, exposed under the `modules` output path.
- Other `flake.<output>.<name>` bindings.
- Literal `self.<output>.<path>` references in `imports` and `modules` lists, so referenced module outputs are merged into the referrer and keep their origin.

Only literal attribute paths are read. Dynamic attributes are skipped, and the `imports` key itself is not shown as an editable value. Attribute sets are walked recursively until a non-set value is reached. Changes are made by replacing the byte span of the original value, so edits apply to existing assignments only.

## Saving and security notes

Changed spans for one file are applied from the end of the file backwards, then the result is sent to `nixfmt` on standard input. If `nixfmt` succeeds, its output is written; if it is missing or exits non-zero, the edited text is written without formatting and without a syntax check. The write uses a temporary file named with `nix-regedit.tmp` in the same directory and renames it over the target.

A source is editable only when its path starts with the selected flake root and does not start with `/nix/store`. Non-editable editors in the dialog are disabled. Writes run with the user's privileges; there is no elevation.

There is no backup, undo history, or cross-file transaction. Flakes are expected to be in Git, so the repository is the recovery path. Files are written one by one; if a later file fails, earlier files may already have changed. The dialog's `nixd` query evaluates the flake to obtain option metadata, so opening a key runs the user's flake evaluation and may fetch inputs; the static scan itself does not evaluate the flake.

## Limits

- The flake selector is fixed to `$HOME/repos`, with a scan depth of three and a fixed skip list.
- Only existing literal assignments are visible and editable. Dynamic attribute names, values created inside `lib.mkMerge`, lists of attribute sets, `map`, `forEach`, or other config-level expressions are skipped or not parsed as individual keys.
- The scanner does not evaluate nixpkgs defaults. Type information beyond the value shape depends on `nixd`; a missing `nixd` leaves raw text editors.
- The tool does not add or remove bindings, edit flake inputs, or restructure a module.
- If `nixfmt` is missing or rejects the result, the edited file is still written unformatted, and syntax is not guaranteed. There is no built-in undo or backup.
- Multiple edited files are not committed atomically. A failure partway through can leave some files rewritten.
- `nixd` option queries may evaluate the selected flake and fetch its inputs; no sandbox is applied.

## Sources

- [nix-regedit README](https://github.com/ojuny-project/nix-regedit/blob/main/README.md)
- [Generated options reference](https://github.com/ojuny-project/nix-regedit/blob/main/OPTIONS.md)
- [NixOS module](https://github.com/ojuny-project/nix-regedit/blob/main/modules/nixos.nix)
- [Flake discovery, dialog, and save flow](https://github.com/ojuny-project/nix-regedit/blob/main/src/main.rs)
- [Static scanner and import following](https://github.com/ojuny-project/nix-regedit/blob/main/src/extract.rs)
- [Span replacement, nixfmt, and atomic write](https://github.com/ojuny-project/nix-regedit/blob/main/src/edit.rs)
- [nixd hover query](https://github.com/ojuny-project/nix-regedit/blob/main/src/nixd.rs)
- [Template Nix settings page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/02-core/11-nixsettings.nix)
