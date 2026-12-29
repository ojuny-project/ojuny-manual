# Minimal template

> Status: implemented 2026-11-12. The flake, setup and generator apps, static check and inventory tests exist. The repository records no full setup run, VM boot test or installer-driven install; the draft leaves those to consuming products.

## What this covers

`ojuny-minimal-template`: its role as the bare valid Ojuny template, requirements, included and excluded pieces, check app behavior, minimal-specific apps and differences, contract summary and unique limits. Shared setup flow is on the `Setup script install` page in `install`, generated-file mechanics and discovery are on the `Flake module contract` page in `core`, and annotation rules are on the `Menu and option annotations` page in `settings-menu`.

## Purpose

The minimal template is the reference starter for building a custom Ojuny template. It is user-facing: fork it, add or remove what you need, and keep the parts that make the configuration installable. It is also the smallest honest example of the template shape installers already accept. There is no special case for Minimal; the standard installer takes a template URL, and any template that installs, boots and runs is interchangeable with any other.

The template definition is behavioral, not a versioned schema:

- The standard installer can install it correctly.
- The setup script can install it correctly.
- After installation, it boots and runs.

Everything else is optional. `nix-settings-gui` is optional because the OS installs and boots without it. Patches are optional because the OS installs and boots without them. A desktop, an application set and a settings GUI can be added on top.

## Requirements and use

Minimal uses the shared NixOS, experimental features, `git`, `python3`, fork
and bootloader requirements on the `Setup script install` page in the `install`
module. The flake declares `x86_64-linux` and `aarch64-linux` systems and two
default hosts, `ojuny` and `ojuny-aarch64`; the draft contract names
`x86_64-linux` as the required system.

Fork the repository, then run the setup app from the fork or from the upstream
flake:

```sh
nix run .#setup
# or
nix run github:ojuny-project/ojuny-minimal-template#setup
```

The fork, branch and prompt flow is documented on the `Setup script install`
page in `install`. Minimal differences: the setup has no desktop pre-build
target list.

To check a fork before installing it:

```sh
nix run .#check
```

## Generated files

Minimal uses the fallback layout: `modules/00-hardware.nix` for `system-hardware` and `system-bootloader`, `modules/00-host.nix` for `flake.nixosConfigurations.<host>`, `modules/00-user.nix` for `users`, and `modules/facter.json` with no module. Discovery by module name, fallback rules, generated-file mechanics and `ojuny.repoPath` are on the `Flake module contract` page in `core` and the `Setup script install` page in `install`. The hardware module has no `@menu`; do not hand-edit it.

The generated user module carries the settings annotations and account data
described on the `Setup script install` page in the `install` module; account
behavior is on the `Users and accounts` page in `users`.

The hand-written `modules/minimal-system.nix` defines the base configuration:

- `flake.modules.nixos.host-imports` importing `system-configuration`, `system-networking`, `system-hardware`, `system-bootloader` and `users`.
- `system-configuration`: options `ojuny.repoPath` (default `repos/nix-flake`) and `ojuny.primaryUser` (default `user`); hostname `ojuny`, `system.stateVersion = "26.11"`, `distroName = "Ojuny"`, `distroId = "ojuny"`, time zone `UTC`, locale `en_US.UTF-8`, console keymap `us`, and experimental features `nix-command` and `flakes`.
- `system-networking`: NetworkManager enabled.

The tracked `00-hardware.nix` and `00-user.nix` are neutral defaults for the two hosts. Generate the machine values before building a real system.

## Check app and generators

`nix run .#check` validates the repository as a template:

- Required files exist: `flake.nix`, `scripts/setup.sh`, `scripts/generate-hw.sh`, `scripts/generate-user.sh`, `scripts/create-new-system.sh` and `scripts/flake_structure.py`.
- Required module declarations exist: `host-imports`, `system-configuration`, `system-hardware`, `system-bootloader` and `users`.
- At least one `nixosConfigurations` host is declared.
- Unless `--static` is passed, the flake evaluates and returns at least one host.

`nix run .#check -- --system` also evaluates the system toplevel derivation and requires generated hardware. `nix run .#check -- --static` skips Nix evaluation. The flake's `checks.template` runs the static check, so `nix flake check` executes it.

The flake also exposes `setup`, `generate-hw`, `generate-user`, `create-new-system`, `prepare-repo`, `regenerate-hardware` and `check`. Shared preparation semantics and argument lists are on the `Flake module contract` page in `core` and the `Setup script install` page in `install`. Minimal adds the `check` app and has no lifecycle app; `ojuny-bootorder` is absent, so matching ISOs fall back to their bundled helper.

## What is included

- A dendritic flake with `nixpkgs`, `flake-parts` and `import-tree`.
- Base system configuration: hostname, state version, Ojuny distribution identity, locale, keymap, NetworkManager and flakes.
- Generated hardware, bootloader, user and host modules.
- The setup, prepare-repo and generator scripts, with the `check` app.
- A static `checks.template`.

## What is not included

- No desktop environment, compositor or graphical session.
- No settings GUI or `@menu` pages beyond the generated user module.
- No application catalog beyond the base system tools.
- No patches, secrets store, binary cache, Hydra or installer implementation.
- No Home Manager input.
- No multi-host shape in the starter beyond the two default system hosts; a user can add hosts after forking.

## Template contract

The draft defines the whole contract as follows. A template is valid when it meets these conditions:

1. An `x86_64-linux` flake with at least one `nixosConfigurations.<host>`.
2. A build that needs no hand-edited machine data in tracked files.
3. Generated hardware, user and host modules at the documented paths.
4. Flake apps for setup and for the generators.
5. No personal names, hostnames, disk UUIDs, keys or password hashes.
6. An install path that the standard installer can drive from the template.
7. The ability to accept an injected user, hostname and hardware profile from an installer without editing the hand-written pages.
8. After installation, the system boots and runs.

To remain installable, keep the module names, collection mechanism and
preparation applications described on the `Flake module contract` page in the
`core` module.

## Extension points

Add capabilities after forking while keeping the contract:

- Add a desktop or compositor as a new `flake.modules.nixos.*` module and import it from `host-imports`. It remains optional unless the base boot path depends on it.
- Add `nix-settings-gui` and settings pages; the annotation rules and module shape constraints are on the `Menu and option annotations` page in `settings-menu`.
- Add an application catalog, patches or a patch switch as separate modules. The base system does not depend on them.
- Add a Home Manager input and modules; the generator behavior is on the `Setup script install` page in `install` and account behavior is on the `Users and accounts` page in `users`.
- Add secrets, a binary cache, a live image base or multiple hosts. `ojuny-liveimg` requires `flake.modules.nixos.liveimg-base` and has no fallback, so a live image needs that module added explicitly.
- Add `system-hardware-quirks` or a facter profile page for hardware-specific profiles; see the `Flake module contract` page in `core` and the `Hardware configuration` page in `hardware`.

Do not hand-edit generated hardware or user files after the setup script writes them. Regenerate hardware with `nix run .#regenerate-hardware` or the setup app.

## Limits

Shared setup and generator limits are on the `Setup script install` page in
`install` and the `Flake module contract` page in `core`; shared hardware limits
are on the `Hardware configuration` page in `hardware`.

- Build a real machine only after generating hardware; the checked-in default otherwise describes the wrong disk.
- `system.stateVersion` defaults to `26.11`; keep the existing value on an installed system.
- The interactive `generate-user` script does not update `ojuny.primaryUser`; set it in the configuration or use `prepare-repo`, which writes it.
- The draft minimum contract names `x86_64-linux`; test other targets before relying on them.
- There is no installer implementation; the template is installed through the Ojuny template setup path or an Ojuny installer.
- The setup and generator helpers trust the current repository; keep one fork and one branch per device and review generated files before rebuilding.

## Sources

- [ojuny-minimal-template README](https://github.com/ojuny-project/ojuny-minimal-template#readme)
- [ojuny-minimal-template DRAFT](https://github.com/ojuny-project/ojuny-minimal-template/blob/main/DRAFT.md)
- [ojuny-minimal-template flake](https://github.com/ojuny-project/ojuny-minimal-template/blob/main/flake.nix)
- [Minimal system module](https://github.com/ojuny-project/ojuny-minimal-template/blob/main/modules/minimal-system.nix)
- [Setup script](https://github.com/ojuny-project/ojuny-minimal-template/blob/main/scripts/setup.sh)
- [Template check](https://github.com/ojuny-project/ojuny-minimal-template/blob/main/scripts/check-template.py)
- [prepare-repo script](https://github.com/ojuny-project/ojuny-minimal-template/blob/main/scripts/prepare-repo.py)
- [ojuny-template module contract](https://github.com/ojuny-project/ojuny-template/blob/main/docs/12-flake-module-contract.md)
