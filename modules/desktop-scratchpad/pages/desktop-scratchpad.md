# Desktop Scratchpad

> Status: design baseline and Rust GTK4/libadwaita implementation are present. The repository has no NixOS module, desktop entry, or D-Bus service; integration comes from an Ojuny patch. No interactive manual verification is recorded in the repository.

## What this covers

What Desktop Scratchpad is, how the Ojuny patch installs and summons it, how its temporary workspace and canvas behave, how files enter and leave it, what its settings are, and where the workspace model stops. It is a temporary spatial file workspace, not permanent storage or a file manager replacement.

## Enable it

Desktop Scratchpad is a flake input with no NixOS module of its own. The Ojuny patch repository supplies the integration. In a template fork:

1. Add the flake input `desktop-scratchpad` with URL `github:ojuny-project/desktop-scratchpad`, using the **Flake Inputs** page or the flake file. The patch declares the input and fails evaluation with an assertion message if `inputs.desktop-scratchpad` is missing.
2. Install the patch with:

```sh
ojuny-patches sync
ojuny-patches install patch-desktop-scratchpad
```

3. Enable **Desktop Scratchpad** on the **Patches** page, or set `ojuny.patch.desktop-scratchpad.enable = true`.
4. Rebuild with `sudo ojuny rebuild`.

The patch installs the package, a Mango bind, and a Mango window rule for app ID `org.ojuny.DesktopScratchpad` marked as a named scratchpad. The default bind is `ALT+grave`, controlled by `ojuny.patch.desktop-scratchpad.modifier = [ "ALT" ]` and `ojuny.patch.desktop-scratchpad.keys = [ "grave" ]`; both lists are editable on the patch page and at least one modifier or key is required.

The bind launches `ojuny-desktop-scratchpad-toggle`. When a visible client with the app ID exists, the script saves its size and offset from its monitor's top-left corner to `$XDG_RUNTIME_DIR/ojuny-desktop-scratchpad-geometry` (falling back to `/tmp`) and hides it. On summon it calls Mango's `toggle_named_scratchpad`, waits up to ten seconds for the app ID to focus, restores the saved size, and moves the window to the saved monitor-relative offset clamped to the current monitor. Toggle diagnostics go to `$XDG_RUNTIME_DIR/ojuny-desktop-scratchpad-toggle.log` (fallback `/tmp`).

To remove it, turn the switch off and rebuild, run `ojuny-patches remove patch-desktop-scratchpad`, remove the `desktop-scratchpad` input if no other patch uses it, then rebuild again.

For a standalone temporary window without Mango integration:

```sh
nix run github:ojuny-project/desktop-scratchpad
```

Without the patch's wrapper, the window does not have monitor placement, named-scratchpad toggling, or remembered geometry.

## Workspace and settings

Each launch creates one fresh empty temporary directory named `desktop-scratchpad.` with a random suffix, owned by the user with owner-only permissions. The default parent is the system temporary directory. Closing the application removes the workspace recursively; a crash or forced termination leaves an abandoned directory that the next launch does not detect or delete. Every file and folder node on the canvas corresponds to a real entry in that temporary directory. Layout, anchors, child order, expansion state, selection, pan, zoom, clipboard markers, and undo history are session-only and are not written into the workspace. Hiding and summoning the scratchpad through the wrapper does not close the process or reset the workspace.

Settings live in `$XDG_CONFIG_HOME/desktop-scratchpad/config.json`, or `~/.config/desktop-scratchpad/config.json`. Missing keys take defaults, invalid fields fall back per key with a warning, and invalid JSON uses all defaults without overwriting the file until a setting changes.

| Key | Values | Default | Applies |
| --- | --- | --- | --- |
| `drag_in` | `"copy"` or `"move"` | `"copy"` | Immediately to the next external drag-in. |
| `drag_out` | `"copy"` or `"move"` | `"copy"` | Immediately to the next drag-out. |
| `prompt_on_close` | boolean | `true` | Immediately to the next close request. |
| `downloads_link` | boolean | `true` | Creates or removes the Downloads shortcut for the running workspace. |
| `workspace_parent` | `null`, empty, or absolute path | `null` | Next process launch; never moves the current workspace. |

`workspace_parent` must be an absolute existing writable directory. An invalid value fails workspace creation with a startup error and non-zero exit; the application does not fall back to another location. When `downloads_link` is on and a Downloads directory exists, the application creates `~/Downloads/scratchpad-link`, or `~/downloads/scratchpad-link` when only the lowercase directory exists, provided the link path is unused. It removes the link on close only if it still points at the workspace.

On close, when `prompt_on_close` is enabled and the workspace is non-empty and changed, the application offers Save, Discard, or Cancel. Save uses the normal Ctrl+S folder chooser; Discard closes; Cancel returns. A clean or empty workspace and a disabled prompt close without asking. Save snapshots the tree to a chosen directory and clears changed state only if the live tree still matches the snapshot.

## Canvas and folders

The window is a single GTK canvas with a left-to-right set of tree structures. Top-level files and folders are structures; an anchor is the canvas position last chosen for a structure. Folder children are placed on concentric rings by depth around the structure root, with weighted angular sectors based on visible subtree size. Expanded folders push neighbouring structures outward, and shrinking structures return elastically to their anchors. Dragging a structure moves it without pushing passive structures, so folders remain valid drop targets.

Panning uses primary-button drag on empty canvas, middle-button drag, Space plus primary drag, and wheel or touchpad scroll without Ctrl. Zoom uses Ctrl plus wheel or pinch, Ctrl+plus/minus, Ctrl+0, and toolbar controls; the range is 25% to 400% and starts at 100%. Home or **Recenter** centres the visible bounding box. Decodable image files show aspect-preserving thumbnails; other files use theme content-type icons.

Folders expand and collapse; new and imported folders start collapsed. Default child order is folders first, then files, sorted alphabetically. Dragging a child around a parent ring snaps to weighted sectors, reorders after crossing a midpoint plus margin, and leaves capture only after crossing an escape boundary. Dragging a nested folder out creates a separate top-level structure. Multi-selection drags preserve an ordered block. Keyboard and context commands include New Folder (Ctrl+Shift+N), New File, Rename (F2), Delete, Copy/Cut/Paste, Move to Root, Copy Out, Save (Ctrl+S), Undo (Ctrl+Z), Open (Enter or double-click), and Escape to cancel a drag or inline entry.

## Files, clipboard, and archives

The workspace tree on disk is authoritative. Creating, renaming, deleting, moving, copying, importing, and extracting update the tree and are reconciled with the disk. External applications opened through the default handler modify the workspace copy; a watcher and rescan reconcile external changes, including changes made while the scratchpad is hidden.

- **Open**: double-click, Enter, or context menu Open launches a file with the system default application. A folder toggles expansion; **Open in File Browser** launches a folder in the file manager.
- **Delete**: Delete asks for confirmation, names included folder contents, and moves entries to the system trash. If the filesystem refuses trash, entries go to a reserved hidden session-trash directory inside the workspace so Undo still works locally; those entries disappear when the workspace closes. System-trashed entries remain in the system trash after close.
- **Copy, cut, paste**: internal copy/cut/paste uses unique names such as `report (2).pdf` and refuses moving a folder into itself or a descendant. Clipboard paste also imports external file URIs as copies, clipboard images as `Pasted Image.png` (PNG), and non-empty plain text as `Pasted Text.txt`. External paste is always a copy.
- **Drag in and out**: external drops copy or move according to the drag settings, with unique names for imports. Move removes the source only after the destination accepts the copy. Dragging out exposes workspace file URIs; Copy Out copies the selected entries into a chosen folder and never removes workspace entries.
- **Archives**: recognized files offer **Extract Here**, **Extract to Folder** (`zip` with stored or deflate entries, `tar`, `tar.gz`/`tgz`, `tar.xz`/`txz`, `tar.bz2`/`tbz2`, `tar.zst`/`tzst`), or **Decompress Here** (gzip, xz, bzip2, zstd). Unsafe paths, symlinks, hard links, special files, encrypted zips, and unsupported compression methods are skipped or refused with a warning or error. Extraction stages output and commits by rename.
- **Undo**: Ctrl+Z reverses the most recent undoable action in LIFO order and validates the recorded state before acting. Undo history is session-only and there is no redo. Pan, zoom, selection, expansion, hiding, and summoning are not undoable.

## Saving and export

Ctrl+S always opens a folder chooser and snapshots the workspace root contents into that directory, preserving relative folders and empty folders without adding the workspace root as an extra folder. The destination must not be the workspace root or inside it. Collisions offer Replace or Cancel. Replace overwrites conflicting files and merges matching folders; a file-versus-folder conflict is refused without deleting target content. Unrelated target entries are never deleted. Saving is a snapshot copy, not a sync link; later changes on either side are not reflected.

Copy Out copies only selected top-level entries and their subtrees, ignores the drag-out copy/move setting, does not change the workspace changed state, and is not undoable. Save and Copy Out are not undoable.

Symlinks, sockets, FIFOs, devices, and other special files are never created by the application and are refused or skipped on import. If an external application creates an unsupported entry in the workspace, it is excluded from the tree model and reported; Save and Copy Out refuse to run while unsupported entries are present so data is not silently omitted.

## Limits and security notes

- The workspace is temporary. Closing the process destroys it, and a new launch restores nothing. A forced termination can leave a workspace directory behind; the next launch neither detects nor cleans it. Layout, zoom, pan, selection, child order, expansion state, and undo history are never saved. Files are edited only by external applications opened through the default handler.
- Files inside the workspace are user-owned and can be changed by any external application that opens them. Changes are detected, but external changes do not create undo entries, and operations that change paths outside the workspace (Save, Copy Out, drag-in Move, drag-out Move, external edits) cannot be undone. Trashed entries left in the system trash are outside the application's cleanup and persist.
- Clipboard file URIs and published workspace paths point into the temporary directory. They stop working when the process closes. The Downloads shortcut also exposes the temporary workspace while the process is alive.
- The application performs no network access and requires no daemon. It runs as the invoking user without a sandbox, so files opened from the workspace run with that user's privileges through their default applications.
- Unsafe archive entries and special files are skipped or refused, but regular files are copied and extracted without malware or content inspection. Whole-tree Save and Copy Out can overwrite conflicting files after confirmation, so choose the destination carefully.
- The repository has no NixOS module, desktop entry, icon installation, or D-Bus activation. The Ojuny patch supplies installation, Mango rule, toggle script, and remembered geometry. Running the flake package directly bypasses those integration pieces. The patch requires the `desktop-scratchpad` input and at least one bind modifier or key; the toggle script uses `mmsg` and depends on the Mango session.
- The design documents specify an interactive manual test matrix covering real drag-and-drop, clipboard handoff, external applications, and compositor behavior, but no recorded interactive run is present in the repository.

## Sources

- [Desktop Scratchpad README](https://github.com/ojuny-project/desktop-scratchpad/blob/main/README.md)
- [Behavioral draft](https://github.com/ojuny-project/desktop-scratchpad/blob/main/DRAFT.md)
- [Design overview](https://github.com/ojuny-project/desktop-scratchpad/blob/main/docs/design/overview.md)
- [Lifecycle and settings design](https://github.com/ojuny-project/desktop-scratchpad/blob/main/docs/design/lifecycle-and-settings.md)
- [Filesystem and data design](https://github.com/ojuny-project/desktop-scratchpad/blob/main/docs/design/filesystem-and-data.md)
- [Interaction design](https://github.com/ojuny-project/desktop-scratchpad/blob/main/docs/design/interaction.md)
- [Configuration loader](https://github.com/ojuny-project/desktop-scratchpad/blob/main/src/config.rs)
- [Preferences window](https://github.com/ojuny-project/desktop-scratchpad/blob/main/src/ui/preferences.rs)
- [Desktop Scratchpad flake](https://github.com/ojuny-project/desktop-scratchpad/blob/main/flake.nix)
- [Ojuny patch module](https://github.com/ojuny-project/ojuny-patches/blob/main/modules/patches/patch-desktop-scratchpad.nix)
- [Ojuny patch metadata](https://github.com/ojuny-project/ojuny-patches/blob/main/patch-desktop-scratchpad/metadata.md)
