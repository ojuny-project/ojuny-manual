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
- A template and system supported by that template. Template-specific systems, flake inputs and pre-build behavior are documented on the template's page. Home Server and modular server templates require at least one server-modules flake input.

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

The clone path is passed to the template as `OJUNY_CLONE_PATH`; `OJUNY_FLAKE_URI` is set from the fork URL, with `git+` prefixed for HTTP(S) URLs. The template registers the host and sets `ojuny.repoPath`; see the `Flake module contract` page in the `core` module for the installed flake location.

## Generated files and prompts

The generator scripts find the target module by its flake module name and keep its location. If no module exists they use the fallback paths. See the `Flake module contract` page in the `core` module for module names, fallbacks and annotations; each template page documents that template's generated file locations.

### `generate-hw`

- Reuses `/etc/nixos/hardware-configuration.nix` when present, otherwise runs `nixos-generate-config --show-hardware-config`.
- Chooses the bootloader by probing `/sys/firmware/efi`, then an existing `/etc/nixos/configuration.nix` that enables systemd-boot or GRUB, then `/sys/firmware`, and asks as a last resort. It writes systemd-boot with `canTouchEfiVariables` on UEFI or GRUB on the root disk on BIOS.
- Detects a split boot layout: when `/efi` is mounted and `/boot` is an XBOOTLDR partition, it writes `boot.loader.efi.efiSysMountPoint = "/efi"` and `boot.loader.systemd-boot.xbootldrMountPoint = "/boot"`. When `/boot` is the ESP, defaults stay in place.
- Adds `boot.initrd.luks.devices."<mapper>".device` lines for open LUKS devices, using the encrypted parent partition's UUID rather than the filesystem UUID inside the mapper. This includes encrypted swap and avoids duplicate lines already present in generated hardware config.
- Runs `nixos-facter` with `sudo` when not root to write the facter report. If `nixos-facter` is missing or the probe fails, it keeps the existing report and continues; the hardware profile becomes `auto` or `unmatched`.
- Writes the `system-hardware` and `system-bootloader` modules, usually into the same generated hardware file, and ensures both imports.

### `generate-user`

`generate-user` is invoked with `--force` and the detected or chosen home state version. It prompts for account details and hashes the password before writing the `users` module; prompt defaults, password hash policy and the generated module shape are on the `Users and accounts` page in the `users` module.

### `create-new-system`

The host step prompts for the hostname. It writes the host configuration module and registers `flake.nixosConfigurations.<hostname>`, adds the host imports wiring, and sets the flake path from `OJUNY_CLONE_PATH`. See the `Flake module contract` page in the `core` module for the configuration, imports and host modules.

## Rebuild choice

The desktop setup app writes the settings configuration expected by `nix-settings-gui` (documented as `~/.config/nix-settings-gui/config.json`, with the flake path, terminal command and rebuild command), then offers:

- `rebuild and reboot`: pre-build compiled targets, run a boot-mode rebuild, then `sudo systemctl reboot`.
- `rebuild (do not reboot)`: pre-build compiled targets and run a boot-mode rebuild; the script prints that you can reboot later with `sudo systemctl reboot`.
- `do not rebuild or reboot`: exit without building. The configuration is complete and can be rebuilt later from the settings menu or by hand.

On rebuild, a template that pre-builds compiled targets runs its list one at a time with `nix build --no-link --max-jobs 1 --print-build-logs`, then runs a boot-mode rebuild against the clone's host. The pre-build list is template-specific and is listed in the template's setup script and page. That boot rebuild is the same effect as:

```sh
sudo ojuny rebuild boot
```

The setup script does not require `ojuny` to be installed before it runs, so it performs the boot build itself and uses sudo for it. Later changes on the installed system use the `ojuny` CLI:

```sh
sudo ojuny rebuild boot     # build and make the new generation the boot default
sudo ojuny rebuild          # build and switch the running system now
```

See the `Build and rebuild` page in the `cli` module for rebuild command semantics and flake resolution.

## Verify

Check that the generated files exist, the host is registered and the working tree is as expected. Generated file locations are template-specific; see the template's page for its layout. For example, on an installed system with the default clone path:

```sh
git -C ~/repos/nix-flake status --short
ojuny flake validate
```

Expected: the generated files exist, the host module declares a `nixosConfigurations` entry, and `git status` is clean or shows only files the script added. No repository records a verified full-run transcript.

## Template-specific setup variants

Console, Home Server, modular server and minimal templates adapt the same fork-based setup flow and expose their own setup, generator, preparation and check apps. Their defaults, generated module layouts, required flake inputs and preparation applications are documented on their template pages: `Console template` in the `console` module, `Home server template` in the `homeserver` module, `Modular server` in the `modular-server` module and `Minimal template` in the `minimal` module.

## If it fails

- Fork prompt, branch validation and clone-target errors: see Fork and run the setup app.
- `experimental Nix feature 'nix-command' is disabled`: see Before you start.
- State-version refusal or invalid-value errors: see Fork and run the setup app and the `Users and accounts` page in the `users` module.
- `setup: could not find a nixosConfigurations host, skipping the rebuild prompt`: see Fork and run the setup app and Verify.
- `generate-user: mkpasswd not found`: see the `Users and accounts` page in the `users` module.
- Missing `nixos-facter` or a failed hardware probe: see `generate-hw`.
- Home Server and modular server `setup: unknown argument` exits 2; check the argument spelling against the app docs.

## Limits

- One flake describes one host. Keep one fork and one branch per device; the setup script clones the named branch and `factory-reset --branch` resets from a named branch. A second fork is not required under that workflow.
- The template does not partition disks and does not use disko. The generated hardware module describes the layout that already exists; partitioning is manual. The generated bootloader module configures NixOS to install systemd-boot on UEFI or GRUB on BIOS during the rebuild.
- Multiboot is an optional rEFInd helper, off by default and UEFI-only. Secure Boot is an optional post-install step; see the `Install routes overview` page.
- Disk and memory use are not measured, and no end-to-end setup run has been recorded. Pre-build target lists are template-specific and run one target at a time, so a target outside the list can still use memory during the rebuild.
- State-version behavior is under Fork and run the setup app and on the `Users and accounts` page in the `users` module.
- The desktop setup source currently contains a test-only branch for the account name `den` that imports a temporary SSH test module when one exists. Do not use that name for a real installation; the module and test path are documented to be removed before release.
- Prerequisites are under Before you start; template-specific system and input requirements are on the template pages.
- The Pro template repository contains no documented setup script or install flow at this time. The draft product installers are described on the `Install routes overview` page; Console, Home Server and modular server templates use the generic setup flow described above rather than their own draft installers.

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
