# Patches

> Status: implemented in `ojuny-patches` 0.1.0, the template and the registry. The owning repositories mark the install commands untested at their checked revisions, and no tagged release exists.

## What this covers

What a patch is, how the template imports and gates patches, which patches arrive pre-included, how to use the registry and `ojuny-patches` to sync, install, inspect and remove a patch, how dependencies are checked, the module shape a patch follows, and the security boundary. It does not teach patch authoring or list every option a patch adds; the generated catalogue and each module are the reference.

## What a patch is

A patch is a Nix module stored in a git repository. Installing a patch copies one `.nix` file into your flake. It is not a package, plugin or separate service manager.

Patches are not installed as packages. They arrive pre-included in the Ojuny template or are copied into the flake by `ojuny-patches install`. There is no package installation step for an individual patch.

The template imports every `patch-*` module under `modules/patches/` through `modules/patches/00-patches.nix`. The import runs while the master switch `ojuny.patches` is enabled on the System page ("Enable patches", default off). A gate in `modules/patches/_gate.nix` keeps option declarations and imports available so the settings scanner can see each patch page, and gates the patch configuration behind the master switch. Each patch wrapper adds its own per-patch enable switch, default off. With either switch off, the patch options stay declared but its configuration is skipped.

Because the flake evaluates the git tree, a module added by hand or by a tool must be staged with `git add` before a rebuild can see it. `ojuny-patches install` stages the copied file in a git flake automatically. The settings GUI Sync action stages the worktree as well.

## Pre-included patches

The desktop template ships six patch modules in `modules/patches/`:

| Patch ID | What it covers | Default behavior and caveats |
| --- | --- | --- |
| `patch-development` | VSCodium with per-language language servers and formatters, optional coding agents, project picker and project scaffolding. | Off until enabled. Owns the VSCodium Home Manager package; do not add a second copy on the host. |
| `patch-docker` | Docker daemon in system or rootless mode, daemon settings, scheduled pruning and declarative containers. | Off until enabled. Does not add users to the `docker` group; use `sudo docker` or rootless mode. Declarative containers are rejected in rootless mode. |
| `patch-flatpak` | Flatpak service with portal integration and the Bazaar application store. | Off until enabled. Adds no Flatpak remote; Bazaar prompts to add Flathub on first launch. |
| `patch-nixshell` | Shell aliases that start `nix shell` with preset package lists. | Off until enabled. Aliases are configurable under `ojuny.apps.nixshell`. |
| `patch-remote-desktop` | RustDesk, waypipe, WayVNC and a VNC/RDP client, optional AnyDesk and TeamViewer, and a Dux bar session indicator. | Off until enabled. The indicator watches selected ports and active sharing state. |
| `patch-virtualization` | libvirt daemon with QEMU, guest lifecycle defaults, optional swtpm and SPICE, virtiofsd, guest agent and virt-manager. | Off until enabled. Does not add users to `libvirtd`; polkit is the intended path. The option namespace is `ojuny.patch.virt`. |

All six have counterparts in the registry and must be kept in step with it. The pre-included copy and the registry copy are separate files; changing one does not change the other. `patch-impermanence` is not pre-included in the desktop template; install it from the registry when needed. The registry offers many more patches; the checked-in `CATALOGUE.md` lists 48 entries at this revision and is the authoritative list for the synced revision. `ojuny-patches list available` is authoritative for the caches on your machine.

## Running `ojuny-patches`

The template installs `ojuny-patches` system-wide with `ojuny-cli`. To run a checkout temporarily, use `nix shell` or `nix run` against `github:ojuny-project/ojuny-cli#ojuny-patches-cli`.

Run `ojuny-patches` as the user who owns the flake. It refuses to run as root or under `sudo` and exits 2, because a root run would create root-owned files and configuration under the user's home and flake directory.

Requirements:

- `git`, `nix`, `jq` and `flock` in the packaged environment.
- Network access the first time a repository is cloned, and for later syncs.
- Write permission on the flake directory and the patch directory.
- Flakes enabled for the surrounding NixOS configuration.

State lives in two XDG locations:

- `$XDG_CONFIG_HOME/ojuny/patches.conf` stores `local_repository` and `patch_directory`.
- `$XDG_CONFIG_HOME/ojuny/repos.list` stores one repository URL per line. It is created with `https://github.com/ojuny-project/ojuny-patches` on first use.
- `$XDG_CACHE_HOME/ojuny/patches` holds one git clone per repository, named after the URL with `.git` removed.

When no `local_repository` is configured, the local repository defaults to the discovered flake, falling back to `~/repos/nix-flake`. `--flake <path>` and `OJUNY_FLAKE` in the environment override the configured value. The patch directory defaults to `modules/patches`. Installed files land at `<local_repository>/<patch_directory>/<id>.nix`.

## Registry commands

| Command | Usage | Behavior |
| --- | --- | --- |
| `sync` | `sync [repo]` | Clone missing repositories or run `git pull --ff-only` on existing ones. The optional argument matches a full URL or the cache name derived from it. A lock serializes concurrent syncs. |
| `list` | `list available\|installed` | Print aligned `ID`, `NAME` and `SOURCE` or `STATUS` columns. `available` scans synced repository caches; `installed` reads `patch-*.nix` in the local patch directory. |
| `configure` | `configure <local_repository\|patch_directory> <value>` | Write one key to `patches.conf` and print the key/value pair. An empty value exits 2. |
| `repo list` | `repo list` | Print repository URLs one per line. |
| `repo add` | `repo add <url>` | Append a URL. Whitespace is rejected with exit 2; an existing URL exits 6. |
| `repo remove` | `repo remove <url>` | Prompt, remove the URL from the list and delete its cache directory. Does not remove patches already copied into the flake. |
| `install` | `install <pattern>` | Resolve one patch, install its missing dependencies first, validate the patch and metadata, copy the module into the flake and stage it with `git add`. |
| `remove` | `remove <pattern>` | Resolve one installed patch, prompt for confirmation unless `--yes` is given, delete the file and stage the removal. |
| `info` | `info <pattern>` | Print metadata, repository, commit, patch path and install state for a registry match, or the basic facts for an installed-only file. |
| `reinstall` | `reinstall <pattern>` | Remove an installed copy and install it again from the synced registry. Local edits to the installed file are lost. |

Global options are `--flake <path>`, `--yes`, `-h`/`--help` and `-V`/`--version`. The `--flake` option overrides the local repository; `--yes` skips prompts in `remove` and `repo remove`.

### Patch patterns

A pattern may be an exact ID, an ID without the `patch-` prefix, or an extended regular expression. Matching is case-insensitive against both the full ID and the unprefixed name. `install zed`, `install patch-zed` and `install '^patch-ze'` resolve the same patch. A pattern that matches several patches prints the candidates to stderr and exits 6. A pattern that matches nothing exits 5. Dependency IDs in metadata are always exact IDs, not patterns.

### Install

Typical use:

```sh
ojuny-patches sync
ojuny-patches list available
ojuny-patches info patch-zed
ojuny-patches install patch-zed
```

Installation checks that the ID matches `^patch-[a-z0-9]+(-[a-z0-9]+)*$`, validates the metadata, parses the module with `nix-instantiate --parse` and checks that it defines a `flake.modules.nixos.<id>` or `flake.modules.homeManager.<id>` output. It installs missing dependencies first, recursing. A dependency cycle prints the cycle and exits 6. A dependency that cannot be found exits 5.

A legacy numbered file `NN-<id>.nix` in the patch directory is renamed to `<id>.nix` during install. If both the numbered file and `<id>.nix` exist, or several numbered files match, install exits 6 and leaves the files for you to resolve. If `<id>.nix` already exists, install prints `already installed: <id>` and returns 0.

Installation is only a file copy plus staging. It does not enable the patch, edit its contents, or rebuild.

### Enable

After installation, open the settings menu and find the patch page under the `Patches` category. Each patch has a main enable switch and its own options. Turn the switch on, then rebuild with `sudo ojuny rebuild` or `sudo ojuny rebuild boot`.

By hand in Nix, enable the master switch and the patch switch, for example:

```nix
ojuny.patches = true;
ojuny.patch.zed.enable = true;
```

The exact option path is set by each patch; read its module or its page. For example the Virtualization patch uses `ojuny.patch.virt.enable` and Flatpak uses `ojuny.patch.flatpak.enable`. Options marked with a patch annotation appear on the page and are written back by the settings GUI.

### Remove

Remove in the safe order:

1. Turn the patch's enable switch off and rebuild. Leave the global `ojuny.patches` switch and the module file in place. The gate keeps the option declarations while skipping the configuration, so evaluation still has a declaration for the option.
2. Run `ojuny-patches remove <id>` and confirm, or pass `--yes`. The module file is deleted and the deletion is staged.
3. Rebuild again.

Removing the module while its enable switch is still on leaves an option set without a declaration and fails evaluation. `remove` does not remove dependencies that other patches may also use. `reinstall` removes and copies the registry file again, overwriting any local edits to the installed module.

## Dependencies

Metadata carries a comma-separated `dependencies` list of exact patch IDs. Dependencies are checked by file presence in the local patch directory, not by version and not by metadata comparison. Any installed file with that ID satisfies the dependency, even if it is older than the dependency expects.

Missing dependencies are installed recursively before the requested patch. A cycle exits 6. A dependency that does not resolve in any synced repository and is not already installed exits 5. There is no version solver and no downgrade path; use `reinstall` or update the registry and reinstall when a patch's requirements change.

## Repository layout and metadata

A patch repository may contain several patches with this layout:

```text
CATALOGUE.md
patch-<name>/metadata.md
modules/patches/patch-<name>.nix
templates/patch-template.nix
```

The ID must match the directory and file: `patch-zed/`, `patch-zed/metadata.md` and `modules/patches/patch-zed.nix`.

Metadata is Markdown with simple `key: value` lines followed by an optional description body:

```text
name: Zed
id: patch-zed
tags: editors, development
description: Installs Zed through home-manager with Stylix theming and an optional default editor setting.
dependencies:
version: 1
```

Required fields are `name`, `id`, `description` and `version`; the catalogue generator requires all five fields including `dependencies`, which may be empty. `id` must equal the directory and file ID. `dependencies` is a comma-separated list of exact IDs. Optional fields include `tags` (comma-separated) and `inputs`, which names extra flake inputs a patch needs. The metadata body is the full patch page shown when a catalogue entry is expanded and is used as the installed patch's notes. The generator script checks required fields, requires a description longer than one word and fails when the checked-in catalogue is out of date.

## Module shape

The reference shape is `templates/patch-template.nix` in the registry. A patch module has:

- An `@menu` header before the first flake binding, with `displayname`, `icon`, `order`, `description`, `category = "Patches"` and `systems = [ "all" ]`.
- `flake.modules.nixos.patch-<name>`, the wrapper. It declares only the enable option `ojuny.patch.<namespace>.enable`, the enable `@option` annotation with group `Patches`, the default `false`, conditional backend imports and the Home Manager `home-manager.sharedModules` link gated on the enable switch and `ojuny.patches`.
- `flake.modules.nixos.<name>-backend`, the NixOS backend. It has an `options = { ... };` section for custom options and a `config = { ... };` section for assignments, `@option` annotations and gated install logic.
- Optional `flake.modules.homeManager.<name>-backend` with the same `options` and `config` sections for Home Manager configuration.

`<namespace>` is the camelCase form of `<name>`: `my-patch` becomes `myPatch`. Option declarations and annotated assignments belong under `ojuny.patch.<namespace>.*` in the backend. Do not put non-enable option declarations, assignments or annotations in the wrapper.

Annotated assignments must sit in a plain attribute set in backend `config` or directly inside `lib.mkIf`. The settings scanner drops annotations inside `lib.mkMerge`, a list literal, `map`, `forEach` or `lib.optionalAttrs`. Fix the module shape instead of working around the scanner.

Backend configuration is gated on both the per-patch enable switch and the master `ojuny.patches` switch. A patch that adds a service, package or Home Manager module should keep that configuration behind the gate so a disabled patch changes nothing.

## Security

A patch is Nix code evaluated with the privileges of the system configuration. It can set any NixOS or Home Manager option, install packages, enable services, open ports, change the desktop or replace components. Enabling a patch builds and activates all of that with root privileges.

The registry does not review what a patch does, and adding a repository or syncing it trusts its contents. Read the module before enabling it. Only add repositories you trust and only install patches you have inspected. A patch that adds a service runs that service on your machine; a patch that grants group membership or configures authentication changes your security posture.

`ojuny-patches` itself runs as an unprivileged user and does not build, enable or activate anything. The risk enters at evaluation and activation. Pinning a repository checkout and reviewing changes between syncs limits surprise changes.

## Limits

- The install, remove and reinstall paths are described from the source and tests; no end-to-end install transcript is recorded at the checked revisions. The commands are untested against a live session and have no tagged release.
- Dependencies are file-presence checks with no version constraints. A stale installed file satisfies a dependency that expects newer options, and dependency removal is manual.
- The pre-included patches in the template and the registry are separate copies. A fix applied to one does not reach the other until both are updated.
- Reinstalling overwrites local edits to an installed module. Removing a file while its switch is on fails evaluation; turn the switch off and rebuild first.
- A manually copied module must be staged with `git add` in a git flake or it is invisible to evaluation. The settings GUI Sync action stages the worktree.
- The core `ojuny` categories do not manage patch stacks such as Docker, Flatpak or libvirt as imperative commands. Those remain declarative patch configuration.
- Patches are third-party content and sit outside the project's support boundary. Disk and memory use are not measured.

## Sources

- [ojuny-patches registry README](https://github.com/ojuny-project/ojuny-patches#readme)
- [Patch catalogue](https://github.com/ojuny-project/ojuny-patches/blob/main/CATALOGUE.md)
- [Patch module template](https://github.com/ojuny-project/ojuny-patches/blob/main/templates/patch-template.nix)
- [ojuny-patches man page source](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-patches-cli/man/ojuny-patches.1.scd)
- [Patch lifecycle, repository layout and security](https://github.com/ojuny-project/ojuny-cli/blob/main/docs/patches.md)
- [ojuny-patches commands](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-patches-cli/lib/commands.sh)
- [ojuny-patches installer](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-patches-cli/lib/install.sh)
- [ojuny-patches metadata parser](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-patches-cli/lib/metadata.sh)
- [ojuny-patches repositories and sync](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-patches-cli/lib/repos.sh)
- [Template patch loader](https://github.com/ojuny-project/ojuny-template/blob/main/modules/patches/00-patches.nix)
- [Template patch gate](https://github.com/ojuny-project/ojuny-template/blob/main/modules/patches/_gate.nix)
- [Settings menu patch section](https://github.com/ojuny-project/ojuny-template/blob/main/docs/02-settings-menu.md)
