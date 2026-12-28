# Setup script install

> Status: the setup script and generators exist for the desktop, minimal, Console, Home Server and modular server templates. No full end-to-end setup run is recorded in the template repositories.

## What this covers

Fork a template, run its setup app on an existing NixOS machine, answer the branch, clone and account prompts, choose whether to rebuild, and check the generated files. It also covers the Console, Home Server and modular server template setup variants and their limits. It does not partition a disk, install NixOS, or configure the desktop settings for you. The setup script assumes a working NixOS system with a bootloader and an existing filesystem layout.

## Before you start

- NixOS already installed and booting on the target machine. On a blank machine, use one of the ISO routes or nix-connect instead.
- The `nix-command` and `flakes` experimental features enabled. A fresh NixOS install has both off, and `nix run` fails before the script starts with `experimental Nix feature 'nix-command' is disabled`.
- `git` on `PATH`, because the script clones your fork.
- `python3` is supplied by the setup app wrapper and does not need to be on `PATH`.
- A GitHub fork of the template. The setup script clones your fork, not the upstream repository.
- `x86_64-linux` or `aarch64-linux` for the desktop template; the minimal template supports the same systems; the Console and modular server templates are `x86_64-linux` only.
- The main desktop template's setup app pre-builds the compiled targets one at a time to limit peak memory. Disk and memory use are not measured.
- The template's own requirements. The Home Server and modular server templates require at least one server-modules flake input; the modular server default is `github:ojuny-project/ojuny-server-modules`.

Enable the experimental features in `configuration.nix`, apply the configuration, and start a new shell before running the setup app:

```nix
nix.settings.experimental-features = [ "nix-command" "flakes" ];
```

When `ojuny` is already available on the machine, apply the change with `sudo ojuny rebuild`; otherwise use the system's existing rebuild tooling.

## Fork and run the setup app

Fork the template on GitHub, then run the setup app from the template flake. The upstream desktop template runs from its remote flake; a template fork can also expose the same app locally:

```sh
nix run github:ojuny-project/ojuny-template#setup
# or from a clone or fork of a template that exposes the app
nix run .#setup
```

Pass a branch before the app runs, or set `OJUNY_BRANCH`:

```sh
nix run github:ojuny-project/ojuny-template#setup -- --branch device/laptop
nix run github:ojuny-project/ojuny-template#setup -- -b device/laptop
OJUNY_BRANCH=device/laptop nix run github:ojuny-project/ojuny-template#setup
```

The script clears the screen and prints fork instructions. The desktop template sequence is:

1. Clear the screen and print the fork instructions: open the template repository, click Fork, and copy the URL of your own fork.
2. Ask for the git URL of your fork. An empty answer stops with `setup: no URL given, aborting`.
3. If no branch was preset, list the branches found by `git ls-remote --heads` and ask `Branch of your fork [repository default]: `. An empty answer uses the repository default; a listed or free-text branch name is accepted. An unreachable fork URL lists no branches and does not fail the script. A non-empty branch is checked with `git check-ref-format --branch`; an invalid name stops with exit 2.
4. Ask for a clone location. The default is `~/repos/nix-flake`, or the value of `OJUNY_CLONE_DIR`. The clone target must not exist; an existing path stops rather than merging.
5. Clone the fork, with `--branch` when given, and wait for a key press.
6. On an existing NixOS install that is not an installer image, detect the previous `system.stateVersion` and `home.stateVersion` from the running Ojuny flake source, a conventional `/etc/nixos` checkout, the running system store or `nixos-option`, then ask for confirmation; if no value can be found, ask for it and refuse to guess or accept an empty or malformed value. On an installer image or fresh install, take the release version from `/etc/os-release`, falling back to `26.11`.
7. Run `generate-hw --force`, `generate-user --force --state-version <home version>` and `create-new-system --force --state-version <system version>`.
8. Run `git add -A` so the flake can see the generated files, then print `Your Ojuny configuration is ready in <path>`.
9. Find the registered `nixosConfigurations` host. If none is found, print `setup: could not find a nixosConfigurations host, skipping the rebuild prompt` and exit 0 with the configuration still in place.
10. Offer the rebuild choices: rebuild and reboot, rebuild without rebooting, or neither.

The clone path is passed to the template as `OJUNY_CLONE_PATH`; `OJUNY_FLAKE_URI` is set from the fork URL, with `git+` prefixed for HTTP(S) URLs. The template registers the host and sets `ojuny.repoPath` so the installed system can project the flake path to `/etc/ojuny/flake-path`.

## Generated files and prompts

The generator scripts find the target module by its flake module name and keep its location. If no module exists they use the fallback paths. The desktop template usually has `modules/07-system/00-hardware.nix`, `modules/01-users/01-user.nix` and `modules/07-system/00-host.nix`; the minimal template uses `modules/00-hardware.nix`, `modules/00-user.nix` and `modules/00-host.nix`. Another template can place the files differently.

### `generate-hw`

- Reuses `/etc/nixos/hardware-configuration.nix` when present, otherwise runs `nixos-generate-config --show-hardware-config`.
- Chooses the bootloader by probing `/sys/firmware/efi`, then an existing `/etc/nixos/configuration.nix` that enables systemd-boot or GRUB, then `/sys/firmware`, and asks as a last resort. It writes systemd-boot with `canTouchEfiVariables` on UEFI or GRUB on the root disk on BIOS.
- Detects a split boot layout: when `/efi` is mounted and `/boot` is an XBOOTLDR partition, it writes `boot.loader.efi.efiSysMountPoint = "/efi"` and `boot.loader.systemd-boot.xbootldrMountPoint = "/boot"`. When `/boot` is the ESP, defaults stay in place.
- Adds `boot.initrd.luks.devices."<mapper>".device` lines for open LUKS devices, using the encrypted parent partition's UUID rather than the filesystem UUID inside the mapper. This includes encrypted swap and avoids duplicate lines already present in generated hardware config.
- Runs `nixos-facter` with `sudo` when not root to write the facter report. If `nixos-facter` is missing or the probe fails, it keeps the existing report and continues; the hardware profile becomes `auto` or `unmatched`.
- Writes the `flake.modules.nixos.system-hardware` and `flake.modules.nixos.system-bootloader` modules, usually into the same generated hardware file, and ensures both imports. The generated hardware module has no `@menu` header and never appears as a settings page.

### `generate-user`

The desktop template's account prompts are:

- Username, default `user`.
- Description or full name, default `Primary account`.
- Extra groups, default `networkmanager wheel video input`.
- Login shell, default `zsh`.
- Password, empty to leave the account locked. The password is hashed with `mkpasswd -m yescrypt`, falling back to `mkpasswd -m sha-512`; the plain text is not written to the flake. Missing `mkpasswd` stops with an error.
- SSH public keys, repeatable; an empty line finishes the list.

The generated output is the `flake.modules.nixos.users` module, or `modules/00-user.nix` on fallback. It carries the Users `@menu` header and an Accounts `@option`, sets `uid = 1000`, assigns the hashed password, authorized keys and shell, sets `ojuny.primaryUser`, and writes `home-manager.users.<name>.home.stateVersion`. `system.stateVersion` is written once by host setup and is not exposed in the settings menu; do not change either state version to match a later release.

### `create-new-system`

The host step prompts `Hostname [ojuny]: ` and defaults to `ojuny`. It writes the host configuration module and registers `flake.nixosConfigurations.<hostname>`, adds the host imports wiring, and sets the flake path from `OJUNY_CLONE_PATH`. In the desktop template these are the `system-configuration`, `host-imports`, and host files; fallback paths are `modules/00-configuration.nix`, `modules/00-imports.nix` and `modules/00-host.nix`.

## Rebuild choice

The desktop setup app writes the settings configuration expected by `nix-settings-gui` (documented as `~/.config/nix-settings-gui/config.json`, with the flake path, terminal command and rebuild command), then offers:

- `rebuild and reboot`: pre-build compiled targets, run a boot-mode rebuild, then `sudo systemctl reboot`.
- `rebuild (do not reboot)`: pre-build compiled targets and run a boot-mode rebuild; the new generation becomes the default on the next boot and the running system is untouched. The script prints that you can reboot later with `sudo systemctl reboot`.
- `do not rebuild or reboot`: exit without building. The configuration is complete and can be rebuilt later from the settings menu or by hand.

On rebuild, the desktop template pre-builds the compiled targets listed in the script one at a time with `nix build --no-link --max-jobs 1 --print-build-logs` (fifteen targets at this revision: `nix-settings-gui`, `nix-regedit`, `nix-shell-gui`, `simple-nix-update-gui`, `simple-nix-update-gui-daemon`, `mango`, `dux`, `dms-greeter`, `nix-cache-discovery`, `nix-builder-discovery`, `nix-cleaner`, `ojuny-welcome`, `ojuny-cli`, `ojuny-patches-cli` and `ojuny-manual`). It then runs a boot-mode rebuild against the clone's host. That boot rebuild is the same effect as:

```sh
sudo ojuny rebuild boot
```

The setup script does not require `ojuny` to be installed before it runs, so it performs the boot build itself and uses sudo for it. Later changes on the installed system use the `ojuny` CLI:

```sh
sudo ojuny rebuild boot     # build and make the new generation the boot default
sudo ojuny rebuild          # build and switch the running system now
```

`ojuny rebuild` resolves the flake path from `--flake`, `OJUNY_FLAKE`, `~/.config/nix-settings-gui/config.json` or the current Git root, so it finds the clone after first boot.

## Verify

Check that the generated files exist, the host is registered and the working tree is as expected:

```sh
ls ~/repos/nix-flake/modules/07-system/00-hardware.nix   # desktop template layout
ls ~/repos/nix-flake/modules/07-system/00-host.nix
ls ~/repos/nix-flake/modules/01-users/01-user.nix
git -C ~/repos/nix-flake status --short
ojuny flake validate
```

On the minimal template, check `modules/00-hardware.nix`, `modules/00-host.nix` and `modules/00-user.nix` instead. Expected: the generated files exist, the host module declares a `nixosConfigurations` entry, and `git status` is clean or shows only files the script added. No repository records a verified full-run transcript.

## Console template setup

`ojuny-console-template/scripts/setup.sh` follows the same fork flow with differences:

- It supports `--branch`/`-b`, `OJUNY_BRANCH` and `OJUNY_CLONE_DIR`. It lists fork branches, prompts for a branch with an empty default, validates it with `git check-ref-format --branch`, and clones it. An existing clone path stops.
- It reads the previous `system.stateVersion` from the running Ojuny flake source or `/etc/nixos/configuration.nix`, defaulting to `26.11` on a fresh system.
- It runs `generate-hw --force`, `generate-user --force` and `create-new-system --force`, with a hostname prompt defaulting to the current host name rather than `ojuny`.
- It asks a single `Rebuild and reboot now? [y/N]` question. On yes it performs a boot-mode rebuild and asks whether to reboot; on no it prints the boot rebuild command for later. The Console setup does not run the desktop pre-build list.
- It exposes `nix run .#check` and `nix run .#check -- --system` to check a fork before installing.

The Console template is `x86_64-linux` only, starts the Steam Big Picture gamescope session, enables `nix-web-gui` on port 8787 and `nix-connect` by default, and has no desktop session. Auto-login does not unlock a LUKS volume at boot, so disk encryption still requires the boot passphrase or a key file.

## Home Server template setup

`ojuny-home-server-template` exposes the regular preparation apps:

```sh
nix run .#prepare-repo -- --root <path> ...
nix run .#regenerate-hardware -- --root <path> ...
nix run .#setup
nix run .#check
```

`nix run .#setup` is the interactive fork path on an existing NixOS system. After the fork URL it lists fork branches and prompts `Branch of your fork [repository default]: `. Choose a listed branch, type another branch name, or leave empty for the repository default. Set the branch up front with `--branch <name>`, `-b <name>`, or `OJUNY_BRANCH=<name>`. An unknown argument prints `setup: unknown argument` and exits 2; an invalid branch prints `setup: invalid branch: <name>` and exits 2.

The preparation apps write the modules named by the flake contract:

- `flake.modules.nixos.system-configuration` for system settings, host name, state version, time zone, locale and keymap.
- `flake.modules.nixos.users` for the user account.
- `flake.modules.nixos.host-imports`, `system-hardware`, `system-bootloader` and `system-hardware-quirks`.
- `flake.nixosConfigurations.<host>` for the host, with `modules/facter.json` as the facter fallback.
- `ojuny.repoPath` as the installed flake location, projected to `/etc/ojuny/flake-path`.

`prepare-repo` prepares a clone in place or copies a template into an empty root; custom installs omit `--template` and prepare `--root` in place, while a bundled installer may pass `--template`. `regenerate-hardware` writes hardware and bootloader modules and the facter report. `ojuny-bootorder` is optional and this template does not require it; the ISO and nix-connect fall back to their bundled helper when it is absent. `nix run .#check` validates required modules, the host, Nix evaluation and absence of the temporary Ojuny test SSH key.

The Home Server template does not partition disks or provision a blank machine. Provisioning and installation are handled by an Ojuny ISO or nix-connect. Its generated files include the detected `system-hardware`, `system-bootloader`, `system-hardware-quirks`, `facter.json` and the generated user account; do not edit generated files by hand. Regenerate hardware with `nix run .#regenerate-hardware`.

## Modular server setup

`ojuny-modular-server` requires NixOS with flakes, `git`, `x86_64-linux`, a fork or clone of the repository, and at least one server-modules flake input (default `github:ojuny-project/ojuny-server-modules`). Fork or clone it, then run:

```sh
nix run .#setup
```

Setup asks for the git URL of your fork, prints its branches and prompts `Branch of your fork [repository default]: `. Press Enter for the default branch, pick a listed branch, or type another branch if the branch list is unavailable. `--branch`, `-b` and `OJUNY_BRANCH` skip the branch prompt. The individual apps can be run when a step must be repeated:

```sh
nix run .#prepare-repo -- --root <path> --username <name> --hostname <name>
nix run .#regenerate-hardware -- --root <path>
nix run .#generate-user -- --force
nix run .#create-new-system -- --hostname=<name>
nix run .#check
```

The setup wrapper clones the fork, generates the hardware and bootloader modules, writes the primary account and records the host name. In the modular server layout the generated files are:

- `modules/01-users/00-user.nix`: the primary account.
- `modules/09-server/00-hardware.nix`: hardware and bootloader modules.
- `modules/09-server/00-host.nix`: the host registration.
- `modules/02-core/01-configuration.nix`: host name, locale and repository path.

`prepare-repo` writes user, host name, state version, time zone, locale and keymap into the modules that declare them. `regenerate-hardware` writes hardware and bootloader modules and the facter report. `check` validates required modules, the host, evaluation and absence of the temporary Ojuny SSH test key. Provisioning a blank machine is handled by the Ojuny ISO or nix-connect, not by this repository. On an existing host, review the generated user, hardware and configuration files, then rebuild with `sudo ojuny rebuild boot`, sign in with the primary account and open the panel at the panel subdomain or port. The panel uses PAM and only groups in `ojuny.webui.allowedGroups` may sign in; the default is `wheel`.

## If it fails

- `setup: no URL given, aborting` means the fork URL prompt was left empty. Run the app again with the URL of your fork.
- `setup: invalid branch: <name>` means `git check-ref-format --branch` rejected the branch; the script exits 2 before cloning.
- `setup: <path> already exists, aborting (remove it or set OJUNY_CLONE_DIR)` means the clone target already exists. Move or remove the old directory, or start the app with another `OJUNY_CLONE_DIR`.
- `experimental Nix feature 'nix-command' is disabled` comes from Nix, not the script. Enable the features, apply the configuration and open a new shell.
- `setup: refusing to guess system.stateVersion` or `setup: refusing to guess home.stateVersion` means an existing install had no readable previous value. Supply the original value from the old configuration; do not invent a new one.
- `setup: invalid system.stateVersion: ...` or `setup: invalid home.stateVersion: ...` means the value is not in the expected two-part form such as `26.11`; the script exits 1.
- `setup: could not find a nixosConfigurations host, skipping the rebuild prompt` means host wiring did not produce a readable host entry. The script exits 0 after printing the configuration path. Check the host module, then rebuild with `sudo ojuny rebuild boot`.
- `generate-user: mkpasswd not found` means the setup wrapper did not provide `mkpasswd`; run the app through `nix run` rather than calling the script directly without its tools.
- If the hardware probe cannot run, `generate-hw` keeps the existing report instead of failing. A missing `nixos-facter` produces a hardware module without a new facter report and the profile becomes `auto` or `unmatched`.
- A branch listing failure on an unreachable fork is not fatal; the prompt accepts a typed branch or uses the repository default. A clone failure from git still stops the script before generation.
- Home Server and modular server `setup: unknown argument` exits 2. Check the argument spelling against the app docs.

## Limits

- One flake describes one host. Keep one fork and one branch per device; the setup script clones the named branch and `factory-reset --branch` resets from a named branch. A second fork is not required under that workflow.
- The template does not partition disks and does not use disko. The generated hardware module describes the layout that already exists; partitioning is manual. The generated bootloader module configures NixOS to install systemd-boot on UEFI or GRUB on BIOS during the rebuild.
- Secure Boot is an optional post-install step for UEFI with systemd-boot. The setup app does not enable it and makes no security guarantee. Multiboot is an optional rEFInd helper, off by default and UEFI-only.
- Disk and memory use are not measured, and no end-to-end setup run has been recorded. The desktop pre-build list covers fifteen targets one at a time, so a target outside that list can still use memory during the rebuild; the Console setup has no pre-build list.
- `system.stateVersion` and `home.stateVersion` are written once and are not exposed in the settings menu. On an existing install the setup script asks for their original values and refuses to guess; keeping an old value is required.
- The desktop setup source currently contains a test-only branch for the account name `den` that imports a temporary SSH test module when one exists. Do not use that name for a real installation; the module and test path are documented to be removed before release.
- The Home Server and modular server setup apps prepare an existing NixOS host. They do not provision a blank machine; use an Ojuny ISO or nix-connect for that. The modular server is `x86_64-linux` only and requires a server-modules flake input; the Console template is `x86_64-linux` only.
- The Pro template repository contains no documented setup script or install flow at this time, and the Pro installer is a DRAFT scope only. The Console, Home Server and modular server templates use the generic setup flow described above rather than their own draft installers.

## Sources

- [ojuny-template README](https://github.com/ojuny-project/ojuny-template#readme)
- [Host setup specification](https://github.com/ojuny-project/ojuny-template/blob/main/docs/03-host-setup.md)
- [Setup script](https://github.com/ojuny-project/ojuny-template/blob/main/scripts/setup.sh)
- [generate-hw](https://github.com/ojuny-project/ojuny-template/blob/main/scripts/generate-hw.sh)
- [generate-user](https://github.com/ojuny-project/ojuny-template/blob/main/scripts/generate-user.sh)
- [create-new-system](https://github.com/ojuny-project/ojuny-template/blob/main/scripts/create-new-system.sh)
- [ojuny-template module contract](https://github.com/ojuny-project/ojuny-template/blob/main/docs/12-flake-module-contract.md)
- [ojuny-minimal-template README](https://github.com/ojuny-project/ojuny-minimal-template#readme)
- [ojuny-console-template setup](https://github.com/ojuny-project/ojuny-console-template/blob/main/scripts/setup.sh)
- [ojuny-console-template README](https://github.com/ojuny-project/ojuny-console-template#readme)
- [ojuny-home-server-template README](https://github.com/ojuny-project/ojuny-home-server-template#readme)
- [ojuny-home-server-template install contract](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/docs/install.md)
- [ojuny-modular-server README](https://github.com/ojuny-project/ojuny-modular-server#readme)
- [ojuny-modular-server install](https://github.com/ojuny-project/ojuny-modular-server/blob/main/docs/install.md)
- [ojuny-cli README](https://github.com/ojuny-project/ojuny-cli#readme)
