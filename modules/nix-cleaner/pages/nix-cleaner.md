# nix-cleaner

> Status: implemented Rust GTK4/libadwaita application and privileged helper. The repository documents the behavior and generated options; no end-to-end manual run is recorded in its documentation.

## What this covers

What `nix-cleaner` shows about the Nix store, how it removes garbage collection roots, the protection and verification rules the helper enforces, the module options and defaults, and where the GUI stops. It does not replace scheduled garbage collection or edit the Nix configuration.

## Enable it

The mainline Ojuny template includes `nix-cleaner` as a flake input and enables its NixOS module from the **Nix settings** page. The **Tools** group has an **Install Nix Cleaner** switch that sets `programs.nix-cleaner.enable = true`; the option itself defaults to `false`. The **System configuration** page also has an advanced **Binaries** group with **Nix cleaner** and **Nix cleaner release tag** controls to choose `auto`, `source`, `latest`, or `tag` for the package source. Rebuild with `sudo ojuny rebuild`.

Enabling the module installs the application and its helper, enables polkit, enables the pkexec wrapper by default (`security.polkit.enablePkexecWrapper = lib.mkDefault true`), and installs the polkit action `dev.den.nix-cleaner.clean`.

For temporary exploration from the flake, run:

```sh
nix run github:ojuny-project/nix-cleaner
```

`nix run` does not install the polkit action, so the application is effectively read-only unless it is started as root. Use the module for a working cleanup path.

## Options and defaults

| Option | Type | Default | Purpose |
| --- | --- | --- | --- |
| `programs.nix-cleaner.enable` | boolean | `false` | Install the application, helper, and polkit action. |
| `programs.nix-cleaner.package` | package | the flake's `nix-cleaner` package | Package that provides the executable and helper. |

The module has no other options. There is no non-NixOS module and no option that schedules cleaning.

## How a scan works

Start `nix-cleaner` from the application menu or a terminal. The window opens with three tabs: **GC Roots**, **Store**, and **Dependency Tree**. Press **Scan** in the header to fill them; a cached index with the same cache version is loaded at startup when present.

The scan runs `nix path-info --all --json --json-format 1` for store metadata, reads the effective `keep-derivations` and `keep-outputs` settings through `nix config show`, discovers roots from the standard Nix and Home Manager locations, builds the reference graph and root closures, and writes an index to `~/.cache/nix-cleaner/index.postcard` unless `NIX_CLEANER_CACHE` overrides the directory.

Root discovery covers:

- `/nix/var/nix/profiles/system` and `system-<n>-link` generations.
- Per-user profiles under `/nix/var/nix/profiles/per-user/<user>/profile*`.
- Home Manager profiles and generations under `~/.local/state/nix/profiles/home-manager`, `~/.local/state/nix/profiles/profile`, `~/.local/state/home-manager/gcroots`, and the legacy `~/.nix-profile`.
- Roots under `/nix/var/nix/gcroots`, including `current-system`, `booted-system`, `per-user` roots, and `auto` links mapped to their destination paths such as `result` links and `~/.cache/nix` roots.

The panels show:

- **GC Roots**: each root, its generation number, estimated space taken, freeable estimate, and protection state. Ticks select roots for cleanup.
- **Store**: store paths grouped by package, with duplicate counts, item sizes, and the GC roots that reach them. Entries with no root are marked unused. Search and sort are available.
- **Dependency Tree**: the closure of a selected root with cumulative and standalone sizes. **Measure on disk** walks one closure and reports block usage, including files shared through hard links.

**Validate** compares the scan's dead set and byte estimate with `nix-store --gc --print-dead` and `df` on the store filesystem. It reports the scan live and dead bytes, Nix's dead path count and size, and the difference between the two dead sets.

## Cleaning and protection

Selecting roots offers **Calculate actual** and **Clean selected**. **Calculate actual** runs a dry run through the helper: it stages the selected root links out of place, runs `nix-store --gc --print-dead` and `nix-store --query --size`, and then restores the links. **Clean selected** asks for confirmation, then stages the links, runs `nix-collect-garbage`, and removes the staged links. With no roots selected, the destructive button becomes **Collect garbage**, which runs `nix-collect-garbage` without unlinking any root.

The GUI refuses to clean a selection containing a protected root. The same rules are recomputed by the helper from a fresh discovery:

- The running system (`/nix/var/nix/profiles/system` and `current-system`).
- The booted system.
- The active and current profile roots, including the current Home Manager generation.
- The newest three system generations and newest three Home Manager generations.
- Roots under `/nix/var/nix/gcroots/`, which are treated as system-owned.
- Nix cache roots under `~/.cache/nix`.

The helper is started with `pkexec`, preferring `/run/wrappers/bin/pkexec` when it is setuid, and the polkit action requires administrator authentication (`auth_admin_keep`). The GUI writes a mode `0600` plan file in the temporary directory containing the user home and the selected symlink and target pairs. The helper then:

- Accepts only plan version 1, an absolute home without `..`, and unique links.
- Allows links only under `/nix/var/nix/profiles/`, `/nix/var/nix/gcroots/per-user/`, `/tmp/`, or the user's home. It explicitly denies `/nix/var/nix/profiles/system`, `/run/`, and `/etc/`.
- Requires each planned link to still be a symlink resolving to the planned target, re-discovers roots, refuses unknown or now-protected roots, and rejects changed targets.
- Takes an exclusive lock on `/run/nix-cleaner-helper.lock` so two operations cannot overlap.
- Stages links under `/nix/var/nix/nix-cleaner-staging-*`, snapshots automatic GC roots that point at selected links, and restores links and automatic roots on a dry run or on failure. A successful clean removes the staging links.

Cleaning is destructive and has no undo after the helper succeeds. The dry run restores links; the real clean does not.

## Limits and security notes

File sizes in the scan are `narSize` values from the Nix database, not disk blocks. **Measure on disk** walks one closure and reports block usage, including shared hard links. A small drift against `nix-store --gc --print-dead` is expected because temporary roots and paths held open by running processes are outside the scan. Derivation paths appear like any other store path. `df` is comparable only when `/nix/store` has its own filesystem.

The helper's allowed prefixes are a deliberate boundary: roots outside the user's home, `/tmp`, profiles, and per-user gcroots cannot be cleaned, and automatic roots under `/nix/var/nix/gcroots/auto` are protected rather than directly selectable. Running the application with `nix run` without the module leaves the polkit action unregistered, so cleanup cannot elevate. Polkit authentication uses `auth_admin_keep`, so the authorization is retained briefly in the session.

The application does not edit `configuration.nix` and does not schedule automatic cleaning. Use `nix.gc.automatic`, `nix.gc.dates`, and `nix.gc.options` on the Nix settings page for scheduled collection. No non-NixOS module is provided.

## Sources

- [nix-cleaner README](https://github.com/ojuny-project/nix-cleaner/blob/main/README.md)
- [Generated options reference](https://github.com/ojuny-project/nix-cleaner/blob/main/OPTIONS.md)
- [NixOS module and polkit action](https://github.com/ojuny-project/nix-cleaner/blob/main/modules/nixos.nix)
- [Helper verification and staging](https://github.com/ojuny-project/nix-cleaner/blob/main/helper/src/main.rs)
- [Root discovery and protection rules](https://github.com/ojuny-project/nix-cleaner/blob/main/engine/src/roots.rs)
- [GUI root panel actions](https://github.com/ojuny-project/nix-cleaner/blob/main/gui/src/panels/roots.rs)
- [Template Nix settings page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/02-core/11-nixsettings.nix)
- [Template binary source controls](https://github.com/ojuny-project/ojuny-template/blob/main/modules/07-system/01-configuration.nix)
