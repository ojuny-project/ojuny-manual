# Offline and discovery images

> Status: offline and discovery ISO targets build and are covered by size and configuration checks. No offline or discovery install has been recorded on hardware. The persistent live image mechanism is marked implementation in progress. The Pro, Console and Home Server installer repositories plan offline and discovery variants but contain only DRAFT scope today.

## What this covers

The non-online image routes: attended and unattended offline ISOs that carry the full system closure, discovery ISOs that pull from LAN cache peers, and the persistent USB live image built by `ojuny-liveimg`. It covers build commands, store contents, size limits, network boundaries, discovery fallback, the live image layout and update model, and limits. It does not repeat the full attended, unattended or minimal screen flows; see the [attended ISO](attended-iso.md), [unattended ISO](unattended-iso.md) and [minimal installer](minimal-installer.md) pages.

## Offline ISO targets

The Calamares installer flake exposes six ISO targets per architecture. The offline pair are separate full-system targets:

- `packages.<system>.ojuny-iso-offline` for the attended Calamares image.
- `packages.<system>.unattended-iso-offline` for the unattended image.

The flake configurations are `nixosConfigurations.ojuny-iso-offline` and `nixosConfigurations.ojuny-unattended-offline` on `x86_64-linux`, with `-aarch64` counterparts on `aarch64-linux`. The six ISOs are separate per-architecture images. `aarch64-linux` artifact base names include `-aarch64-linux` and output file names include `-aarch64`; `x86_64-linux` output names stay unchanged.

The minimal installer has no offline closure or offline target. Its two ISOs are the online image and the discovery image.

### Build offline images

Attended offline ISO:

```sh
nix build .#packages.x86_64-linux.ojuny-iso-offline
nix build .#packages.aarch64-linux.ojuny-iso-offline
```

Unattended offline ISO:

```sh
nix run .#make-unattended-iso -- --offline \
  --system aarch64-linux \
  --flake "$HOME/repos/my-template" \
  --disk /dev/disk/by-id/...
```

The unattended target system defaults to the host, the template defaults to the desktop template, and the image is copied to `result-unattended/`. The attended image lands under `result/iso/*.iso`. See [Unattended ISO install](unattended-iso.md) for the full wrapper option set.

### Size limit

An 8 GB USB key has about 7.4 GiB usable. The installer flake check enforces a hard limit of 8,000,000,000 bytes and warns at 7,400,000,000 bytes. Check a built image with:

```sh
scripts/check-iso-size.sh path/to/image.iso
```

If an image is too large, the documented reduction order is: remove the latest-kernel target first, then extra bootloader packages, then non-default shell and locale extras. Do not remove the full system or the main target closure.

### What the offline store contains

- The full live system closure from the full-system target.
- The installed target toplevel and its `.drvPath`.
- The latest-kernel target toplevel and its `.drvPath`.
- GRUB, `grub2_efi` and `efibootmgr` for the `x86_64-linux` boot paths; `aarch64-linux` carries `efibootmgr` and uses the systemd-boot EFI path.
- `x86_64-linux` microcode packages on `x86_64-linux` only.
- `fish` and `glibcLocales` for the install-time choices.
- A target closure that matches the image architecture.

The image does not include the full build-dependency closure. Including it pulls in sources, `-dev` and `-man` outputs and can add tens of GiB. Add a specific path only when a manual offline test reports it missing.

Hardware is generated at install time. The prebuilt target uses a generic hardware module with the target architecture's `nixpkgs.hostPlatform`. The package closure matches; the final toplevel and initrd are built locally from the offline store. Squashfs compression uses the x86 BCJ filter only on `x86_64-linux`; `aarch64-linux` uses architecture-neutral xz settings. The generated preload path list is selected per system and the `aarch64-linux` image does not include the x86 preload list.

### Offline network boundary

The offline images carry the target closure and the template's locked flake inputs, so the default full-system install runs without network. The offline preload copies the flake inputs and the target system toplevels, not the build frontier. The ISO store keeps the frontier and the live store remains the substituter, so build-time paths are copied on demand instead of being pushed to the target up front.

Unusual hardware modules, out-of-tree drivers, optional patches and a custom template that needs paths absent from the live store still need network or a cache. The offline ISO is significantly larger than the online image. On `aarch64-linux`, target derivations built locally copy build inputs, including source trees, `-dev` outputs and build-time toolchains, into the target store; those paths remain during install, so the target disk must have room for the build frontier in addition to the installed system closure.

The offline variants do not configure Wi-Fi either. The attended and unattended offline routes use the same disk, home drive and LUKS2 options as their online counterparts.

### Options, firmware and verification on offline images

Offline images use the same install options as the online variants of their route:

- Attended offline uses the Calamares template, users, partition, home and summary pages. The partition page offers erase, replace and alongside modes, ext4 or btrfs/xfs/f2fs root, optional LUKS2 root and swap choices of none, swap without hibernate, or swap with hibernate. The home page offers `none`, `reformat` with ext4/btrfs/xfs/f2fs and optional LUKS2, or `existing` for ext4/btrfs/xfs/f2fs or an existing LUKS partition. NTFS is not resized and vfat/NTFS home partitions are rejected.
- Unattended offline uses the same settings wrapper flags as the online variant: `--template`/`--flake`, `--branch`, `--system`, `--disk`, `--firmware`, `--mode`, `--host`, `--username`, `--full-name`, `--shell`, `--swap-size`, `--home-mode`, `--home-disk`, `--home-partition`, `--home-filesystem`, `--home-encrypt`, `--home-passphrase`, `--encrypt`, `--encryption-passphrase`, `--ssh-key`, `--confirm-seconds`, `--final-action`, `--clone-relative`, `--state-version` and `--output`. Firmware is fixed when the ISO is built. Disk selection at boot uses the same filters as the online image: internal whole disks, not removable or USB, not read-only, at least 8 GiB, not the live medium and not mounted.
- Both offline routes support `x86_64-linux` with EFI/systemd-boot or BIOS/GRUB, and `aarch64-linux` with UEFI/systemd-boot only. BIOS is rejected for `aarch64-linux` builds.

For verification after an offline install, check that the install completes without network access, the installed system boots, the desktop starts where the template has one, and `sudo ojuny rebuild` succeeds on the installed system without network. The generated hardware module should record the layout, including `fileSystems."/home"` when a home drive was selected, and LUKS devices should prompt for their passphrases at boot. The install log is at `~/ojuny-install.log` on the installed system.

If an offline install fails, check whether the image is under the 8,000,000,000 byte limit, whether the selected firmware matches the machine, and whether the template needs a path absent from the offline store. Unusual hardware modules, out-of-tree drivers, optional patches or custom template paths need network or a cache and will fail offline if the path is not preloaded. The offline image does not configure Wi-Fi, so a wired connection is needed for any fallback. A build or boot failure in the unattended route leaves the target without an automatic reboot and starts a shell on tty1; an attended failure writes details to `/tmp/ojuny-install.log` and `~/ojuny-install.log` on the installed system.

### Offline hardware matrix

The installer repository lists this manual hardware matrix for offline images:

- Attended, EFI, ext4, network disconnected.
- Attended, EFI, LUKS, network disconnected.
- Attended, BIOS, ext4, network disconnected.
- Attended, BIOS, LUKS, network disconnected.
- Unattended, EFI, ext4, custom and bundled, network disconnected.
- Unattended, EFI, LUKS, custom and bundled, network disconnected.
- Unattended, BIOS, ext4, custom and bundled, network disconnected (`x86_64-linux` only).
- Unattended, BIOS, LUKS, custom and bundled, network disconnected (`x86_64-linux` only).
- Attended and unattended, EFI, `aarch64-linux`.

For each case the checklist asks to verify that the install completes, the installed system boots, the desktop starts, and a rebuild works without network access. Use `sudo ojuny rebuild` on the installed system for that check. No row is recorded as run.

## Discovery images

Discovery images are small live environments that use `nix-cache-discovery` to find Ojuny cache peers on the same LAN and pull closures from them instead of rebuilding or downloading from the public cache alone.

| Route | Discovery target | Architecture |
| --- | --- | --- |
| Attended Calamares | `packages.<system>.ojuny-iso-discovery` | `x86_64-linux`, `aarch64-linux` |
| Unattended | `packages.<system>.unattended-iso-discovery` | `x86_64-linux`, `aarch64-linux` |
| Minimal terminal installer | `packages.x86_64-linux.ojuny-minimal-iso-discovery` | `x86_64-linux` |

The attended discovery image runs `nix-cache-discovery` and points the installer at the local cache. The unattended discovery ISO runs `nix-cache-discovery` on port 5055 and points the install service at the local cache; the service waits for the local cache instead of the public cache. The minimal discovery ISO runs `nix-cache-discovery` and uses the local daemon as its only substituter; it needs a reachable LAN cache peer that holds the template closures. Without a reachable peer or a peer holding the closure, all three fall back to normal substituters such as `cache.nixos.org` and behave like the online image. A slower install without a peer is not a failed install.

Discovery images still need a wired network connection to reach peers and the fallback cache. They do not configure Wi-Fi.

## Persistent live image with ojuny-liveimg

`ojuny-liveimg` builds a bootable persistent USB image from a configured Ojuny template. It is a live USB route rather than an installer to an internal disk: the OS runs from a read-only partition with an overlay, and `/home` lives on a separate partition so the operating system can be replaced without touching user data.

### Requirements and template contract

- Nix with `nix-command` and `flakes`.
- `x86_64-linux` or `aarch64-linux`; the template and its packages must support the target system.
- A template exposing `flake.modules.nixos.liveimg-base`. The builder stops with a named error when the module is missing; there is no fallback.
- A USB device for install. The installer refuses internal disks and mounted devices.

The template's `liveimg-base` module imports the configured system minus build-host hardware and the ordinary install layout. It includes configuration, networking, desktop, applications, users, updates and the first-boot wizard, and excludes generated hardware, quirks, bootloader, Secure Boot, multiboot, recovery and boot-order modules. The liveimg layer adds filesystems, bootloader, portable hardware and impermanence. It also fixes a generic GPU mode where the template requires it.

The built-in template needs a user. Pass `--username` and `--hashed-password`, plus `--hostname` and `--fullname` when needed. The build copies the template and runs its `prepare-repo` application to write the single user, home-manager wiring and `ojuny.primaryUser`. A custom template is built as-is unless user flags are passed.

### Build the image

```sh
nix run .#build -- --size 32G
nix run .#build -- \
  --template github:you/ojuny-template \
  --size 64G \
  --root-size 32G \
  --home-size 24G \
  --output ~/images/ojuny.img
```

The image is written to `ojuny-liveimg.img` by default. `--size` is the total planned layout with a minimum of 16G. `--root-size` sets the OS root partition and `--home-size` sets the home partition. Without an explicit split, root is half of the usable space with an 8G floor and home takes the remainder with a 2G floor. An update must use the same `--root-size` as the installed stick.

A GitHub web URL is converted to a flake reference, so `https://github.com/you/ojuny-template` becomes `github:you/ojuny-template`. `--branch` selects a template branch. For `github:` and `gitlab:` references the branch is appended to the ref, for example `github:you/ojuny-template/device/laptop`; for `git+`, `http`, `https`, `ssh` and `git@` references it is added as a `ref` query parameter. `path:` and local templates cannot select a branch; use a git reference instead.

The built-in template prompts interactively from `build` when it runs on a terminal unless `--username` and `--hashed-password` are passed. With no arguments, `nix run .#default` starts the interactive wizard:

```sh
nix run .#default
```

The wizard asks for the action (build, install or update), template (builtin or custom), template branch, builtin user name and password, sizes, output and USB device. For a custom git template it runs `git ls-remote --heads` and lists repository branches; pick one by number or name, or type another branch, or leave empty for the template default. The TUI desktop entry `ojuny-liveimg-tui` runs the same wizard through `pkexec`.

One fork can serve several devices with one branch per device. Each branch carries that device's hostname, users and packages and builds its own USB image.

### Install and update the USB stick

```sh
sudo nix run .#install -- \
  --device /dev/sdX \
  --image ojuny-liveimg.img \
  --size 32G \
  --yes

sudo nix run .#update -- \
  --device /dev/sdX \
  --image ojuny-liveimg.img \
  --size 32G \
  --root-size 32G \
  --yes
```

The installer writes the image and applies the same disko layout to create and format the `ojuny-home` partition. Use `--home-size` to set the home partition explicitly. The updater verifies the `ojuny-os` and `ojuny-home` layout and the marker on the home partition, then writes only the BIOS boot, ESP and OS root partitions. The GPT and home partition are left untouched.

### Layout and runtime model

| Partition | Size | Filesystem and label | In OS image |
| --- | --- | --- | --- |
| BIOS boot | 1M | `EF02` | yes |
| ESP | 4G | vfat `ojuny-boot` | yes |
| OS root | `--root-size` | ext4 `ojuny-os` | yes |
| home | `--home-size` | ext4 `ojuny-home` | no |

`/` is tmpfs. `/nix/.ro-store` is the read-only OS partition, `/nix/.rw-store` is tmpfs, and `/nix/store` is an overlay with the read-only store as lower and tmpfs as upper. `/home` is the `ojuny-home` partition mounted from initrd with `neededForBoot = true` before activation and the greeter. Impermanence persists `/var/lib/nixos` from `/home/.ojuny-persist`; `/home` and `/var/lib/nixos` survive OS updates. NixOS activation creates each normal user's home directory with the correct owner, and the liveimg activation marks the first-boot wizard complete per user.

The current boot journal is written to `/home/.ojuny-liveimg-logs/boot.log`, with the previous boot in `boot.previous.log`. Periodic diagnostics are written to `/home/.ojuny-liveimg-logs/diagnostics.txt`; `ojuny-liveimg-diagnostics` updates the snapshot on demand. Mount the `ojuny-home` partition on another system to read these after a boot failure. `ojuny-liveimg-preload` resolves desktop applications and common commands from the system and user environments, expands their Nix store closures, and touches them into memory with `vmtouch` before the greeter starts. Both ext4 filesystems disable lazy inode and journal initialization, and `/home` is mounted with `noatime`.

Boot uses GRUB with removable EFI and the BIOS path. The OS image is a GPT disk with a BIOS boot partition, an ESP and the ext4 OS root labelled `ojuny-os`.

### Live image limits

- The OS partition size is fixed at first install. An update must use the same `--root-size` as the installed stick.
- Updating the USB stick the machine booted from is not possible. Use a host system or a second live medium.
- Package installs and system changes outside `/home` and `/var/lib/nixos` are transient.
- The template must provide `flake.modules.nixos.liveimg-base`; there is no fallback.
- Cross-architecture builds use the normal cross or remote-builder path and stop when the template or a package does not support the target system.
- The mechanism document is marked implementation in progress at the time of writing; no hardware run is recorded.

## Draft product installer variants

The Pro, Console and Home Server installer DRAFT files each plan attended online, offline and discovery ISOs, plus an unattended ISO with a declarative answer file. The Console and Home Server drafts also mention a raw disk image for dedicated hardware if a persistent-image path is reused. Nothing is built in those repositories; their DRAFT files describe intended scope and limits, including `x86_64-linux` only, no Wi-Fi in unattended paths, and no Secure Boot enrollment. The existing generic offline and discovery ISOs cannot install those product-specific templates selectively; use the generic routes with those templates or wait for the draft installers.

## Limits

- No offline or discovery install run is recorded on hardware. The manual offline hardware matrix is pending.
- Offline images cover the default full system and common install choices only. Unusual hardware modules, out-of-tree drivers and optional patches still need network or a cache.
- Offline images are significantly larger than online images and are checked against 8,000,000,000 bytes; an 8 GB USB key may be close to its usable limit.
- Discovery needs a reachable LAN cache peer for the fast path; without one it falls back and can be as slow as an online install.
- None of these routes configures Wi-Fi.
- The minimal installer has no offline image. Only the Calamares installer has attended and unattended offline ISO targets.
- `ojuny-liveimg` uses a fixed OS partition size, cannot update a stick while booted from it, and treats changes outside `/home` and `/var/lib/nixos` as transient.
- The Pro, Console and Home Server installer offline and discovery variants are drafts with no code or images.

## Sources

- [Offline install images](https://github.com/ojuny-project/ojuny-installer/blob/main/docs/offline-install.md)
- [ojuny-installer README](https://github.com/ojuny-project/ojuny-installer#readme)
- [Unattended install ISO](https://github.com/ojuny-project/ojuny-installer/blob/main/docs/unattended-install.md)
- [ojuny-minimal-installer README](https://github.com/ojuny-project/ojuny-minimal-installer#readme)
- [ojuny-minimal-installer limits](https://github.com/ojuny-project/ojuny-minimal-installer/blob/main/docs/limits.md)
- [ojuny-liveimg README](https://github.com/ojuny-project/ojuny-liveimg#readme)
- [ojuny-liveimg mechanism](https://github.com/ojuny-project/ojuny-liveimg/blob/main/docs/mechanism.md)
- [ojuny-liveimg template contract](https://github.com/ojuny-project/ojuny-liveimg/blob/main/docs/template-contract.md)
- Repository DRAFT files: `ojuny-pro-installer/DRAFT.md`, `ojuny-console-installer/DRAFT.md`, `ojuny-home-server-installer/DRAFT.md`
