# Minimal template

> Status: implemented 2026-11-12. The flake, setup and generator apps, static check and inventory tests exist. The repository records no full setup run, VM boot test or installer-driven install; the draft leaves those to consuming products.

## What this covers

`ojuny-minimal-template`: its role as the bare valid Ojuny template, requirements, setup app and branch selection, generated files, the check app, what is included and excluded, the template contract and extension points. It does not cover the full desktop template, settings pages or installer internals.

## Purpose

The minimal template is the reference starter for building a custom Ojuny template. It is user-facing: fork it, add or remove what you need, and keep the parts that make the configuration installable. It is also the smallest honest example of the template shape installers already accept. There is no special case for Minimal; the standard installer takes a template URL, and any template that installs, boots and runs is interchangeable with any other.

The template definition is behavioral, not a versioned schema:

- The standard installer can install it correctly.
- The setup script can install it correctly.
- After installation, it boots and runs.

Everything else is optional. `nix-settings-gui` is optional because the OS installs and boots without it. Patches are optional because the OS installs and boots without them. A desktop, an application set and a settings GUI can be added on top.

## Requirements and use

- A fork of the repository. The setup app clones your fork, not the upstream copy.
- NixOS already installed and booting, with the `nix-command` and `flakes` experimental features enabled. Enable them in `configuration.nix`, apply the change, and open a new shell.
- `git` on `PATH`.
- `python3` is supplied by the setup app wrapper and does not need to be on `PATH`.
- An existing bootloader and filesystem layout. The setup app does not partition a disk or install NixOS; use an Ojuny ISO or nix-connect for a blank machine.
- The flake declares `x86_64-linux` and `aarch64-linux` systems and two default hosts, `ojuny` and `ojuny-aarch64`. The draft contract names `x86_64-linux` as the required system.

Fork the repository, then run the setup app from the fork or from the upstream flake:

```sh
nix run .#setup
# or
nix run github:ojuny-project/ojuny-minimal-template#setup
```

The setup app asks for the git URL of your fork, lists branches from the fork, asks which branch to use, and asks for a clone location. Afterwards it runs the hardware, user and host generators, adds the files to Git, and offers a rebuild.

To check a fork before installing it:

```sh
nix run .#check
```

## Branch selection and setup prompts

The setup script stays the same shape as the standard template flow:

1. Enter the git URL of your fork. An empty answer stops with `setup: no URL given, aborting`.
2. If no branch was preset, the script lists heads from the fork with `git ls-remote --heads`. An empty answer uses the repository default; a listed name or free text is accepted. An unreachable fork lists no branches but does not fail the script.
3. A non-empty branch is checked with `git check-ref-format --branch`; an invalid name stops with exit 2. Skip the prompt with `--branch <name>`, `-b <name>` or `OJUNY_BRANCH=<name>`. A missing `--branch` value or an unknown argument exits 2.
4. Choose a clone location. The default is `~/repos/nix-flake`, or `OJUNY_CLONE_DIR`. An existing path stops the script rather than merging.
5. Clone the fork at the chosen branch.
6. Read the previous `system.stateVersion` from the running Ojuny flake source or `/etc/nixos/configuration.nix`, defaulting to `26.11` on a fresh system.
7. Run `generate-hw --force`, `generate-user --force --state-version <version>`, and `create-new-system --force --state-version=<version> --hostname=<host>`. The hostname prompt defaults to the current host name.
8. Run `git add -A`, then offer a rebuild. Answering yes performs a boot-mode rebuild and asks whether to reboot. Answering no leaves the configuration ready and prints how to rebuild later.

On an installed system, apply later changes with the `ojuny` CLI:

```sh
sudo ojuny rebuild          # build and switch the running system
sudo ojuny rebuild boot     # build and make the new generation the boot default
```

The setup app offers the boot-mode rebuild itself. The minimal setup has no desktop pre-build target list.

## Generated files

| File | Module | Contents |
| --- | --- | --- |
| `modules/00-hardware.nix` | `system-hardware` and `system-bootloader` | Filesystems, swap, kernel modules, CPU microcode and host platform, plus systemd-boot on UEFI or GRUB on BIOS. Reuses `/etc/nixos/hardware-configuration.nix` when present, otherwise runs `nixos-generate-config --show-hardware-config`. Adds open LUKS device lines by parent partition UUID, detects a split `/efi` plus XBOOTLDR layout, and selects BIOS GRUB from the root disk or an explicit boot device. |
| `modules/00-host.nix` | `flake.nixosConfigurations.<host>` | Host registration. `create-new-system` adds a host entry using `self.modules.nixos.host-imports`; the generators update the configuration hostname, state version and repository path in `modules/minimal-system.nix` or the discovered configuration module. |
| `modules/00-user.nix` | `users` | Generated account module with a `@menu` header, account description, `uid = 1000`, hashed password, groups, optional shell and SSH keys. `prepare-repo` also writes `ojuny.primaryUser`; the interactive generator leaves that option at its default. The generator hashes the password with `mkpasswd` using yescrypt, falling back to sha-512; an empty password leaves the account locked. |
| `modules/facter.json` | no module | Written when `nixos-facter` succeeds. If the probe fails or the tool is missing, the existing report is kept or no report is written. The minimal base configuration does not import a facter profile page. |

`generate-hw` bootloader detection uses `OJUNY_BOOTLOADER` when set, then the UEFI firmware probe, then an existing `/etc/nixos/configuration.nix`, then `/sys/firmware`, and asks as a last resort. The hardware module is rewritten by `generate-hw`; do not hand-edit it.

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

The flake also exposes these preparation apps for the installer and for manual use:

| App | Purpose |
| --- | --- |
| `setup` | Interactive fork clone and generation flow. |
| `generate-hw` | Write the hardware and bootloader modules and run the facter probe. Accepts `--force`. |
| `generate-user` | Write the user module. Accepts `--force`, `--state-version`, `--home-manager` and `--no-home-manager`. |
| `create-new-system` | Write hostname, state version, repository path and host registration. Accepts `--force`, `--state-version=` and `--hostname=`. |
| `prepare-repo` | Prepare a clone in place or copy a template into an empty root. Accepts `--root`, `--template`, `--username`, `--fullname`, `--hashed-password`, `--shell`, `--hostname`, `--timezone`, `--locale`, `--keymap`, `--state-version`, `--clone-relative`, `--select`, `--home-manager`, `--no-home-manager`, `--force` and `--non-interactive`. |
| `regenerate-hardware` | Regenerate the hardware and bootloader modules for a root or a mounted target root. Accepts `--root`, `--target-root`, `--firmware`, `--boot-device` and `--extra-boot-config`. |
| `check` | Validate the template, optionally with system evaluation. |

The apps discover files by flake module name and keep a module file in its existing location. When no module exists they write the fallback paths under `modules/`. The minimal template does not expose an `ojuny-bootorder` app; that helper is optional in the template contract and matching ISOs fall back to their bundled helper.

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
- No Home Manager input. The generators omit the Home Manager user block when the flake does not declare `home-manager`.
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

For another outcome, keep the same module names and collection: the installer and settings tools find `system-configuration`, `users`, `host-imports`, `system-hardware`, `system-bootloader`, `system-hardware-quirks` and `flake.nixosConfigurations.<host>` by declaration, not by path. `prepare-repo` and `regenerate-hardware` are the preparation apps installers and nix-connect look for; `ojuny-bootorder` is optional. `ojuny.repoPath` is the single source of truth for the installed flake location and defaults to `repos/nix-flake` under the primary user's home.

## Extension points

Add capabilities after forking while keeping the contract:

- Add a desktop or compositor as a new `flake.modules.nixos.*` module and import it from `host-imports`. It remains optional unless the base boot path depends on it.
- Add `nix-settings-gui` and settings pages using the `@menu` and `@option` annotation rules. Annotated options must stay in plain attribute sets, not lists, `map`, `forEach`, `lib.mkMerge` or `lib.optionalAttrs`.
- Add an application catalog, patches or a patch switch as separate modules. The base system does not depend on them.
- Add a Home Manager input and modules. `generate-user` detects `home-manager` in `flake.nix` and writes the user Home Manager block automatically; `prepare-repo` can force the choice with `--home-manager` or `--no-home-manager`.
- Add secrets, a binary cache, a live image base or multiple hosts. `ojuny-liveimg` requires `flake.modules.nixos.liveimg-base` and has no fallback, so a live image needs that module added explicitly.
- Add `system-hardware-quirks` or a facter profile page for hardware-specific profiles. `regenerate-hardware` supports it once the module exists or uses the fallback path.

Do not hand-edit generated hardware or user files after the setup script writes them. Regenerate hardware with `nix run .#regenerate-hardware` or the setup app.

## Limits

- The starter has no desktop, graphical session, settings GUI, application catalog, patches or secrets. It is not a comfortable daily-driver desktop by itself.
- No full setup run, VM boot test or installer-driven install is recorded in this repository; the draft leaves those to consuming products. The repository has static and inventory checks, not a recorded hardware boot.
- The default `modules/00-hardware.nix` describes a generic `/dev/sda1` root and BIOS GRUB layout for the two default hosts. Build a real machine only after generating hardware; otherwise the configuration describes the wrong disk.
- `system.stateVersion` defaults to `26.11`. On an existing install the setup script reads the previous value, and the value should not be changed to match a later release.
- The interactive `generate-user` script does not update `ojuny.primaryUser`; it stays at its `user` default. If you choose a different username through `setup`, set `ojuny.primaryUser` in the configuration, or use `prepare-repo`, which writes it.
- `generate-hw` overwrites the generated hardware module and depends on `nixos-generate-config`. `nixos-facter` is optional; if the probe fails or the tool is missing, the existing facter report is kept or none is written.
- No Home Manager input is present. The generated user module omits the Home Manager block until a fork adds the input and enables it.
- The flake declares `x86_64-linux` and `aarch64-linux` hosts, but the draft minimum contract names `x86_64-linux`; test any other target before relying on it.
- There is no `ojuny-bootorder` app, no lifecycle app and no installer implementation. The template is installed through the Ojuny template setup path or an Ojuny installer.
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
