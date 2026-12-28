# Flake module contract

> Status: implemented in the template and installer tooling. The contract and fallback shapes are covered by repository checks; no install across every fork layout is recorded end to end.

## What this covers

How Ojuny tools find generated files inside a template flake, which flake module each generated file declares, where the flake lives on an installed system, the preparation applications a template can expose, the live image base module, and the shape constraints on annotated settings. It describes the contract, not a walkthrough of installation.

## Finding files by module, not path

Ojuny tools find files by the flake module they declare, not by a directory under the template. A fork may keep `modules/07-system/`, flatten everything into `modules/`, or use its own nested layout. The module name and the flake's collection mechanism are what the tools rely on.

## Generated content and fallbacks

| Generated content | Module name | Fallback when no module exists |
| --- | --- | --- |
| System settings | `flake.modules.nixos.system-configuration` | `modules/00-configuration.nix` |
| User account | `flake.modules.nixos.users` | `modules/00-user.nix` |
| Host imports | `flake.modules.nixos.host-imports` | `modules/00-imports.nix` |
| Hardware | `flake.modules.nixos.system-hardware` | `modules/00-hardware.nix` |
| Bootloader | `flake.modules.nixos.system-bootloader` | Same file as hardware |
| Hardware quirks | `flake.modules.nixos.system-hardware-quirks` | `modules/backend/00-hardware-quirks.nix` |
| Host | `flake.nixosConfigurations.<host>` | `modules/00-host.nix` |
| Facter report | No module | `modules/facter.json` |
| Multiboot switch | `ojuny.multiboot.enable` | No fallback; the feature stays off |
| Live image base | `flake.modules.nixos.liveimg-base` | None; required by `ojuny-liveimg` |

When a module exists, the tool rewrites that file and keeps its name and location. When no module exists, the tool writes the fallback under `modules/`.

The facter report is found anywhere in the flake. If no report exists, `modules/facter.json` is used. The imports module may also live anywhere; the tool adds `self.modules.nixos.<name>` to its first `imports = [ ... ];` list. The fallback imports file defines `flake.modules.nixos.host-imports`.

Generated settings modules carry the `@menu` and `@option` annotations the settings GUI expects. The generated hardware and hardware quirks modules carry no `@menu` header, so the settings scanner skips them and they never appear as pages.

## Selecting between duplicates

If more than one file declares the same module, an interactive caller is asked to choose. Installer and unattended callers are non-interactive and select the first sorted path. `prepare-repo` accepts `--select` to choose explicitly.

## Flake location

`ojuny.repoPath` is the single source of truth for the installed flake location. It defaults to `repos/nix-flake` under the primary user's home, and may be set to an absolute path. The configuration backend expands a relative path against the primary user's home and projects it to `/etc/ojuny/flake-path` with mode `0644`. Tools that need the installed flake read that file; do not hardcode another location.

The same backend exports `OJUNY_REPO_PATH` and `OJUNY_FLAKE` as environment variables and writes `/etc/ojuny/flake-source` as a link to the source that built the system. The source marker does not store state versions; setup evaluates the source when it needs them.

The `ojuny` CLI resolves its flake root from `--flake` or `OJUNY_FLAKE` first, then `/etc/ojuny/flake-path`, then the flake path in `~/.config/nix-settings-gui/config.json`, then the current Git root, and finally `~/repos/nix-flake`. The flake path on the settings menu is on [System configuration](configuration.md).

## Preparation applications

A template may expose its preparation as `nix run` applications. An installer built for the template uses these applications when present and falls back to its bundled preparation when absent. The bundled fallback is shaped to the template that ISO was built with, so a fork that keeps that shape can remove the applications and still install with its matching ISO.

`nix-connect` is not Ojuny-specific. It recognizes an Ojuny template only when both `prepare-repo` and `regenerate-hardware` are present, and it uses both to install the template remotely. Its generic install path is not shaped to an arbitrary Ojuny template. `ojuny-bootorder` is optional. Omni-compatibility is not guaranteed: an installer that was not built with the template's shape needs the template's own applications.

| Application | Purpose | Matching-ISO fallback when absent |
| --- | --- | --- |
| `prepare-repo` | Prepare a clone in place: write the user, host, configuration, and imports. | The matching ISO writes the user, host, and configuration modules with its bundled shape. |
| `regenerate-hardware` | Write the hardware and bootloader modules for the target. | The matching ISO runs `nixos-generate-config` and writes the hardware and bootloader modules with its bundled shape. |
| `ojuny-bootorder` | Save, restore, or install the firmware boot order. | The matching ISO uses its bundled `ojuny-bootorder` helper. |

`prepare-repo` accepts `--root`, `--username`, `--fullname`, `--hashed-password`, `--shell`, `--hostname`, `--state-version`, `--clone-relative`, `--timezone`, `--locale`, `--keymap`, `--force`, `--non-interactive`, and `--select`. A custom install omits `--template` and the application prepares `--root` in place. The bundled install passes `--template` to copy a store template into an empty root.

`regenerate-hardware` accepts `--root`, `--target-root`, `--firmware`, `--boot-device`, and `--extra-boot-config`. It also accepts `--profile-only` to rewrite the hardware quirks module for the selected or detected nixos-hardware profile without running the full hardware generation, and `--profile <slug>` to force a profile for one run. A `/home` filesystem mounted below `--target-root` is recorded as `fileSystems."/home"`; when that device differs from the root device, its btrfs subvolume option is left unchanged.

`ojuny-bootorder` uses the installer's environment contract: `OJUNY_BOOTORDER_MODE`, `OJUNY_BOOT_MOUNT`, `OJUNY_RECOVERY_ENABLED`, and `OJUNY_BOOTORDER_PREVIOUS`. In service mode it can create the Linux Boot Manager entry and the Ojuny Recovery entry when missing, then maintain the firmware boot order.

A template that needs different preparation exposes the application and keeps that preparation in its own repository. When an application exists, it is preferred. When it is absent, an ISO built with the same template shape uses its bundled fallback. An installer built for a different shape, such as `nix-connect`'s generic path, needs the applications.

## Live image base

The live image base lives in the template backend, for example `modules/backend/liveimg.nix`. It declares `flake.modules.nixos.liveimg-base` and imports the modules the live image keeps while excluding the build host's hardware and the ordinary install boot layout. `ojuny-liveimg` reads that module directly and stops when it is missing. There is no fallback path for it; a template without the module cannot serve as a live image base.

## Constraints

- Follow the settings GUI limitations: annotated options stay in a plain attribute set or directly inside `lib.mkIf`. Do not nest annotated options in a list, `map`, `forEach`, `lib.mkMerge`, or `lib.optionalAttrs`.
- Do not change `nix-settings-gui/src/scan.rs` to descend into lists or apply nodes. Change the module shape instead, so the scanner still sees the annotations in source order.
- A generated module must still be collected by the fork's flake and imported by the host imports module. The fallback files are collected by the template's `import-tree ./modules`; a fork with another collection mechanism must keep the same module names and collect the generated files.

## Limits

- Omni-compatibility across template shapes is not guaranteed. Installers built without the matching shape need the template's `prepare-repo` and `regenerate-hardware` applications, and `nix-connect` recognizes an Ojuny template only when both exist.
- Duplicate module declarations are resolved silently in unattended installers by choosing the first sorted path. Use `--select` with `prepare-repo` when the choice matters.
- `liveimg-base` has no fallback, and multiboot stays off when its module or option is absent.
- Generated files keep their discovered location. A hand-written template file is not rewritten merely because a fallback path differs from the layout in use.
- The contract is verified by repository checks and static tooling; no end-to-end install against every supported fork layout is recorded.

## Sources

- `docs/12-flake-module-contract.md` in `ojuny-template`
- `docs/03-host-setup.md` in `ojuny-template`
- `modules/backend/01-system/01-configuration-backend.nix` in `ojuny-template`
- `modules/backend/liveimg.nix` in `ojuny-template`
- `modules/flake/apps.nix` and `modules/flake/packages.nix` in `ojuny-template`
- `scripts/regenerate-hardware.py`, `scripts/prepare-repo.py`, and `modules/backend/01-system/bootorder.sh` in `ojuny-template`
- `src/lib/discovery.sh` and `src/ojuny-cli/man/ojuny.1.scd` in `ojuny-cli`
