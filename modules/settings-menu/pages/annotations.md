# Menu and option annotations

> Status: implemented in the `nix-settings-gui` scanner and documented in its comment-syntax reference. Described from the parser, tests, and docs; no live window session is recorded.

## What this covers

The six block-comment markers that configure `nix-settings-gui`, the keys accepted by `@menu`, `@option`, and `@table-item`, the common widgets, visibility and live-apply directives, and the module shapes that bind or drop an annotation. It also covers file templates, insert snippets, and the descriptor sidecar. The window and save flow are in [settings.md](settings.md).

## Markers

Each marker body is a sequence of Nix assignments parsed with the same lossless parser as the rest of the file, so values are real Nix literals. The six markers are:

| Marker | Placement | Purpose |
| --- | --- | --- |
| `/* @menu ... */` | Once in a file, usually near the top | Makes the file a menu and sets its title, order, category, and visibility. |
| `/* @option ... */` | Directly above an assignment | Renders one control for that option. |
| `/* @table-item ... */` | Directly above a row inside a table | Sets per-row label, hidden flag, or visibility for `table-attrset` and `table-list`. |
| `/* @template ... */` | Top of a `_`-prefixed file under `templates/` | Defines a scaffold for the Add file dialog. |
| `/* @snippet ... */` | Top of a file | Defines a reusable fragment inserted by an Add button. |
| `/* @insert ... */` | Inside a module body | Marks where a snippet's button appears. |

Every annotated file remains valid Nix for other tooling.

## Menu header (`@menu`)

A file becomes a menu only when it contains a `@menu` comment. The first one is the header, wherever it sits. A file without one is not listed. When `displayname` is omitted, the menu title is the file stem.

```nix
/* @menu
   displayname = "Audio";
   icon = "audio-card-symbolic";
   order = 40;
   description = "Sound server and controls";
   category = "02-Core";
   systems = [ "x570" "webhost" ];
   hidden = false;
*/
```

| Key | Type | Default | Meaning |
| --- | --- | --- | --- |
| `displayname` | string | file stem | Title in the left menu list. |
| `icon` | string | generic icon | Theme icon name. |
| `order` | integer | `1000` | Sort key within the category; lower comes first. |
| `description` | string | option description | Subtitle under the title. |
| `category` | string | none | Heading shown verbatim in the menu list. |
| `systems` | list of strings | shared | Restricts the menu to listed hosts. Empty or absent means shared; `"all"` matches every host. |
| `hidden` | boolean | `false` | Hides the menu until the Advanced toggle is on. |

Categories are sorted as plain strings, so a numeric prefix such as `02-Core` both orders the heading and appears in it. Annotated values are grouped by `@option group` and sorted by `order`; explicit `groupOrder` and `order` values come before unset ones, which keep source order.

## Option directive (`@option`)

An `@option` comment binds to the attribute path of the assignment directly below it. It works at any depth: above a leaf it configures that leaf, and above an attribute set it configures the whole subtree.

```nix
/* @option
   label = "Enable PipeWire";
   widget = "switch";
   group = "Sound Server";
*/
services.pipewire.enable = true;
```

An annotation supplies rendering metadata only. It does not declare the option. The option must exist in the module system option tree; otherwise it may be missing from the picker or render without type data.

### Core directives

| Key | Type | Meaning |
| --- | --- | --- |
| `widget` | string | Forces a control instead of the type-derived default. |
| `label` | string | Display label; defaults to the option's short name or description. |
| `description` | string | Helper text; defaults to the `nixd` description. |
| `group` | string | Sub-heading within the menu. |
| `groupOrder` | integer | Rank of the group; groups with a value sort first. |
| `order` | integer | Sort key within a group or menu. |
| `advanced` | boolean | Collapses the control under the Advanced section. |
| `hidden` | boolean | Renders only while the Advanced toggle is on. |
| `readonly` | boolean | Shows the control disabled. |
| `nullable` | boolean | Adds an unset toggle for a `nullOr` option. |
| `pattern` | string | Regular expression a `text` value must match. |
| `placeholder` | string | Hint text for `text` and `multiline`. |
| `rows` | integer | Visible height of a `multiline` or `raw` editor. |
| `homeManager` | boolean | For `users`: also maintain the sibling `home-manager.users` block. Default `false`. |

### Number, list, and choice directives

| Key | Type | Meaning |
| --- | --- | --- |
| `choices` | list | Values for `dropdown` and `radio`. |
| `min`, `max` | number | Bounds for `spin` and `slider`; setting both turns `spin` into a slider. |
| `step` | number | Increment for `spin` and `slider`. |
| `digits` | integer | Decimal places for a float `spin`. |
| `unit` | string | Suffix shown after a number, such as `"MB"` or `"s"`. |
| `itemLabel`, `addLabel` | string | Row label and Add button label for a `list`. |
| `itemType` | `expression` or `string` | How a `list` row serializes; default `expression` keeps literal behavior. |

### Visibility and live apply

| Key | Type | Meaning |
| --- | --- | --- |
| `visibleWhen.path` | string | Another option in the same menu that governs visibility. |
| `visibleWhen.equals` | literal or list | Governing value must equal one of the values. |
| `visibleWhen.notEquals` | literal | Governing value must not equal this value. |
| `applyCommand` | string | Shell command run immediately when the value changes. |

`visibleWhen` is evaluated live and scoped to the menu. With neither condition set, the control shows while the governing value is truthy. When both are set, both must hold. If the named option is not found in the menu, the control stays visible, so a stale path does not hide a setting. A control hidden by its dependency is not written on save.

`applyCommand` runs in the flake root. `%%val%%` is replaced by the setting's plain text, with string quotes removed, and passed as a single argument. Changes are debounced before the command runs, so a slider drag sends one command with the final value, and only one command runs at a time. The file is untouched until Save, so the change lasts only for the running session.

### Table directives

`table-attrset` and `table-list` edit a set of rows where each row is an attribute set.

| Key | Meaning |
| --- | --- |
| `columns` | Field names shown, in order. Fields not listed are hidden. |
| `columnTypes` | Per-column editor hints: `bool`, `int`, `float`, `str`, `icon`, or `dropdown`. |
| `choices` | Values for a `dropdown` column. |
| `keyEditable` | Whether cell keys are editable; default `false`. |
| `firstValueEditable` | Whether the first cell's value is editable; default `false`. |
| `iconDir` | Directory for icons added by an `icon` column, relative to the file; defaults to `./icons`. |

Without an override, boolean cells render as switches, numbers as spin controls, and other values as text. `table-attrset` uses the attribute key as the row identity; `table-list` uses the first column value.

A `@table-item` comment directly above a row accepts only `label`, `hidden`, and `visibleWhen.path`, `visibleWhen.equals`, and `visibleWhen.notEquals`. Rows use built-in add and remove buttons, not `@snippet`.

### Bespoke widget directives

These directives configure the specialized widgets.

| Widget | Directives |
| --- | --- |
| `keybinds` | `bindFields`, `bindFieldTypes`, `bindPreview`, `bindSort`, `bindKeyField` replace the default bind schema. Unknown fields are preserved. |
| `wallpaper` | `wallpaperDir` (default `./wallpapers`), `presetSource`, `presetOption`. |
| `docker` | `imageField`, `portsField`, `volumesField`, `environmentField`, `autoStartField`, `autoStartDefault`. |
| `facter` | `reportPath`, `profileCatalog`. |
| `font`, `icon-theme`, `cursor-theme` | `packageOption`, plus `monospace` for `font` and `variant` (`dark` or `light`) for `icon-theme`. |
| `file` | `fileDir` (default `./files`), `fileExtensions`. |
| `server-modules` | `manifestPath` (default `/etc/ojuny/server-modules/inputs.json`), `command` (default `server-modules`). |
| Generic and grid widgets | `gridRegistry`, `gridEnabled`, `maxColumns` (default `4` for `horizontal-submodule`), `disabledFeatures` (relative feature paths the widget hides and omits on save). |

`gridRegistry` lists card ids for the generic `grid-configuration` picker; `gridEnabled` controls whether it writes an `enabled` field per card. `disabledFeatures` entries are relative to the attached option, such as `width`, `hdr`, or `hdr.sdrEotf`.

### Submodules

A `submodule` renders an annotated attribute set as a nested group of controls, with its own heading, imported-from footer, and indentation up to four levels. Submodules nest. `horizontal-submodule` lays labelled children side by side in a wrapping equal grid, preserves declaration order, and is not nestable; `maxColumns` caps the children per line.

Inside an annotated submodule block, unannotated children are still scanned and rendered. Give a child that must stay out of the GUI `hidden = true` with Advanced off.

## Widgets

The widget name decides the control and how the value serializes.

| Widget | Serialized Nix |
| --- | --- |
| `switch` | `true` or `false` |
| `dropdown`, `radio` | one of the `choices` |
| `spin`, `slider` | integer or float literal |
| `text` | quoted string |
| `multiline` | quoted string, or indented string when it contains newlines |
| `path` | quoted path string or relative path literal |
| `package` | package expression such as `pkgs.name` |
| `packages` | list of package expressions |
| `list` | list literal |
| `color` | `#rrggbb` string |
| `raw` | verbatim value in a monospace editor |
| `submodule`, `horizontal-submodule` | nested attribute set |
| `table-attrset`, `table-list` | set of sets or list of sets |

Collection widgets use their own shapes: `bar`, `dock`, `menu`, `plugins`, `users`, `keybinds`, `monitors`, `wallpaper`, `facter`, `docker`, `mounts`, `secureboot`, `server-modules`, `theme`, `font`, `icon-theme`, `cursor-theme`, `layout`, `bar-presets`, `nixosModules`, `hmModules`, and the grid and file pickers. `nixosModules` and `hmModules` select flake modules for a top-level `imports` list. The `mounts` widget attaches to a mountpoint-keyed `fileSystems` attribute set and writes mount rows with Edit, Remove, Add mount, Add tmpfs, and Add bind mount, preserving fields it does not model.

## Binding rule and module shape

`@option` attaches to the assignment directly below it in the same container. The repository rule is that annotated options stay in a plain attribute set or directly inside `lib.mkIf`; they must never be placed in `lib.mkMerge`, a list literal, `map`, `forEach`, or `lib.optionalAttrs`. The scanner in `nix-settings-gui` and the template limitations document are stricter about `lib.mkIf`: an annotation inside an `lib.mkIf` body is dropped because the scanner does not descend into the conditional body. The reliable pattern is to keep the annotated assignment in a plain `config = { ... }` set and leave only unannotated gated logic inside `lib.mkIf`.

This fails and the control does not appear:

```nix
config = lib.mkMerge [
  {
    /* @option widget = "switch"; label = "Enable example"; */
    ojuny.example.enable = true;
  }
];
```

So do a list literal of attribute sets, a list produced by `map` or `forEach`, and `lib.optionalAttrs`:

```nix
config = lib.optionalAttrs active {
  /* @option widget = "switch"; label = "Enable example"; */
  ojuny.example.enable = true;
};
```

This works:

```nix
/* @option widget = "switch"; label = "Enable example"; */
ojuny.example.enable = true;

config = lib.mkIf active {
  services.example.enable = true;
};
```

The same restriction applies to option discovery, not only to annotations. An option declared inside `lib.mkMerge`, a list of attribute sets, or another config-level expression may never appear in the option tree the GUI walks. Declare options at the top level of a module's `options` attribute, and put annotated defaults in a plain `config = { ... }` set.

The recommended optional-feature shape is a thin wrapper module plus a permanent backend:

- The wrapper declares the enable option, annotates and assigns its toggle in a plain `config` set, imports the backend, and links any Home Manager backend through `home-manager.sharedModules`.
- The backend declares its options at top level and keeps annotated assignments in its plain `config` set next to any gated install logic.
- Conditional logic uses `lib.mkIf` around unannotated assignments or backend imports, never around annotated blocks.

A checklist before submitting a module: every `@option` sits directly above its assignment in a plain set; no annotation is inside `lib.mkMerge`, a list, `map`, `forEach`, or `lib.optionalAttrs`; option declarations are at top level; and the page renders the label, group, order, and `visibleWhen` gate.

## File templates (`@template`)

Files under a flake root `templates/` directory become entries in Add file. The file is `_`-prefixed so the flake's `import-tree` filter and the scanner ignore it, and starts with a `@template` comment. The comment is stripped when the file is created; the rest may start with a normal `@menu` header. Placeholders are written `%%name%%` and replaced with dialog values; unknown tokens stay untouched.

| Key | Default | Meaning |
| --- | --- | --- |
| `label` | file name | Entry shown in the Kind dropdown. |
| `kind` | `nixos` | `nixos`, `home`, or `raw`. |
| `filename` | `<stem>.nix` | Default new-file name. |
| `output` | `modules/<kind>` | Default directory, relative to the flake root. |
| `placeholders.<name>.label` | the name | Field label. |
| `placeholders.<name>.default` | empty | Prefilled value. |
| `placeholders.<name>.hint` | empty | Placeholder text when empty. |

Placeholder order follows first appearance in the comment.

## Insert snippets (`@snippet` and `@insert`)

A `@snippet` comment at the top of a file defines a reusable fragment; an `@insert` comment marks where its button appears. Pressing the button opens a fill-in dialog even when there are no placeholders, then inserts the fragment at the marker's line start so the marker shifts down. The inserted text keeps its own `@option` comments, and `nixfmt` rewrites both markers to `#` line comments on save; the scanner reads either form.

A `@snippet` takes `name` (required), `label` (defaults to the name), `snippet` (required; `body` is accepted as a fallback), and `placeholders.<name>.label`, `.default`, and `.hint`. An `@insert` takes `name` (required), `label` (overrides the snippet label), `group` (places the button at the end of that group), and `order` (default `1000`). Use `#` line comments for annotations inside a multi-line snippet body so the enclosing block comment is not closed early.

## Multi-system flakes

With flake-parts and the dendritic layout, shared modules live under `flake.modules.*` and hosts under `flake.nixosConfigurations.*`. The system-only filter checks the selected host's module import graph. `@menu systems` overrides the graph when present, and `hosts/<host>/` is the fallback for files without a recoverable origin. A menu with no restriction is shared and appears in both modes. `systems = [ "all" ]` keeps a menu available to every host.

A top-level `imports` list in a `flake.modules.nixos.*` body is detected as a `nixosModules` control; one in a `flake.modules.homeManager.*` body becomes `hmModules`. Each lists the flake's available modules of that kind.

## Descriptor sidecar

An `@option` comment needs a literal assignment to annotate. Values inside freeform sets, such as a shell's settings blob, can instead be described by a JSON descriptor sidecar passed with `--descriptors <file>` or `NSG_DESCRIPTORS`. A descriptor carries a full option path, widget, and the usual label, description, group, order, choices, bounds, tier, and apply directives. An `@option` annotation always wins over a descriptor. See the descriptor schema in the `nix-settings-gui` repository for the JSON shape and merge precedence.

## Limits

- An annotation cannot create an option; declare the option in a module's top-level `options` attribute.
- Dynamic attribute names (`${...}`) and non-literal keys are not addressable and produce no control.
- A value wrapped in `let`, `with`, or parentheses is peeled for detection and preserved on write; a value wrapped in a function call is not rewritten.
- An annotation inside `lib.mkMerge`, a list literal, `map`, `forEach`, `lib.optionalAttrs`, or an annotated `lib.mkIf` body is dropped. Move the assignment into a plain set rather than changing the scanner.
- Custom widgets own their data. `facter` and `docker` expect literal shapes; the menu editor only reads and writes `desktop.ojuny.dankMenu.menu` and never removes extra entries merged at build time.
- A control hidden by `visibleWhen` is not written on save.
- No live window session with these markers is recorded for this manual page.

## Sources

- [nix-settings-gui comment syntax](https://github.com/ojuny-project/nix-settings-gui/blob/main/docs/comment-syntax.md)
- [nix-settings-gui architecture](https://github.com/ojuny-project/nix-settings-gui/blob/main/docs/architecture.md)
- [nix-settings-gui scanner tests](https://github.com/ojuny-project/nix-settings-gui/blob/main/src/scan.rs)
- [nix-settings-gui descriptor schema](https://github.com/ojuny-project/nix-settings-gui/blob/main/docs/descriptor-schema.md)
- [Template settings GUI limitations](https://github.com/ojuny-project/ojuny-template/blob/main/docs/05-settings-gui-limitations.md)
- [Template flake module contract](https://github.com/ojuny-project/ojuny-template/blob/main/docs/12-flake-module-contract.md)
