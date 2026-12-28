# Ojuny Live Image

> Status: implementation in progress. Applies to the repository on 2026-12-13. The CLI, NixOS modules and Python checks exist, but `docs/mechanism.md` marks the mechanism in progress and no end-to-end USB build, install or update run is recorded.

## What this covers

`ojuny-liveimg` turns a configured Ojuny template into a bootable persistent USB image. The operating system lives on a read-only partition with a temporary root and an overlay store, while `/home` lives on its own partition. Replacing the OS image updates the system without touching `/home`.

This page covers the build, install and update commands, sizing, the template contract, branch selection, USB device safety, and the limits of the current implementation.

## Requirements

- Nix with the `nix-command` and `flakes` features enabled.
- `x86_64-linux` or `aarch64-linux`. The template and its packages must support the target system.
- A template that exposes `flake.modules.nixos.liveimg-base`. There is no fallback when the module is missing.
- For install and update: a USB whole disk and root privileges. The installer refuses non-USB disks, partitioned devices, read-only disks, mounted devices, the root disk and the live boot medium.
- For the builtin template: a user and hashed password, supplied interactively or with `--username` and `--hashed-password`.

## Storage layout

The USB layout is a GPT disk with four partitions:

| # | Partition | Size | Filesystem or label | In the OS image |
| --- | --- | --- | --- | --- |
| 1 | BIOS boot | 1M | `EF02` | yes |
| 2 | ESP | 4G | vfat, label `ojuny-boot` | yes |
| 3 | OS root | `--root-size` | ext4, label `ojuny-os` | yes |
| 4 | Home | `--home-size` | ext4, label `ojuny-home` | no |

The OS image contains the BIOS boot, ESP and OS root partitions only. Install applies the same disk layout to create and format the home partition. Update writes only the first three partitions and leaves the GPT and home partition untouched.

GRUB is configured with removable EFI support and the BIOS path. Both ext4 filesystems are created with lazy inode and journal initialization disabled, and `/home` is mounted with `noatime`.

## Runtime model

- `/` is a 4G tmpfs.
- `/nix/.ro-store` is the read-only `ojuny-os` partition.
- `/nix/.rw-store` is a tmpfs upper layer, with `/nix/store` as an overlay over the read-only store.
- `/home` is the `ojuny-home` partition, mounted from initrd with `neededForBoot`.
- Impermanence persists `/var/lib/nixos` from `/home/.ojuny-persist`.
- NixOS user activation creates each normal user's home directory with the correct owner, so `/home/<name>` is writable on first boot and after updates.
- The live image activation marks the first-boot wizard complete for each normal user under `/home/<name>/.config/ojuny-welcome/config.json`.
- The current boot journal is written to `/home/.ojuny-liveimg-logs/boot.log`, with the previous boot in `boot.previous.log`. Periodic diagnostics are written to `/home/.ojuny-liveimg-logs/diagnostics.txt`; `ojuny-liveimg-diagnostics` refreshes the snapshot on demand.
- `ojuny-liveimg-preload` resolves the desktop applications and common commands from the system and user profiles, expands their store closures and warms them into memory with `vmtouch` before the greeter starts.

## Build

From a checkout of `ojuny-liveimg`:

```sh
nix run .#build -- --size 32G
```

The image is written to `ojuny-liveimg.img` unless `--output` is given. To set the split or build from a custom template:

```sh
nix run .#build -- \
  --template github:you/ojuny-template \
  --size 64G \
  --root-size 32G \
  --home-size 24G \
  --output ~/images/ojuny.img
```

A GitHub web URL such as `https://github.com/you/ojuny-template` is converted to `github:you/ojuny-template`.

Useful build options:

- `--template REF` selects a template flake reference. Without it the builtin `ojuny-template` input is used.
- `--branch NAME` selects a template branch.
- `--username`, `--hashed-password`, `--fullname` and `--hostname` prepare a user. `--username` and `--hashed-password` must be passed together. `--hostname` defaults to `ojuny`.
- `--system` selects the target Nix system instead of detecting the host architecture.
- `--output PATH` sets the raw image path.
- `--qcow2` converts the raw image to a qcow2 copy beside it.
- `--build-memory N` is passed to the image builder script.
- `--dry-run` prints the commands without building the image.

The builtin template needs a user because its default account has no password. When `build` runs on a terminal it prompts for the missing user. For non-interactive use pass `--username` and `--hashed-password`. A custom template is built as-is unless user flags are passed.

When a user is supplied, the build copies the template and runs its `prepare-repo` application with `--root`, `--template`, `--username`, `--hashed-password`, `--hostname` and `--non-interactive`. The template's `prepare-repo` writes one `users.users.<name>` account, its `home-manager.users.<name>` block and `ojuny.primaryUser`. It rewrites the template users module, so extra imports placed there must be added conditionally by the template's own `prepare-repo` or imported from a module that `prepare-repo` does not rewrite.

The build then runs `nix build` for the image, moves the produced `.raw` file to the output path, prints the size and SHA-256 hash, and leaves the raw image in place when `--qcow2` is used. If the image builder fails, the error suggests that the OS root partition is probably too small for the template closure.

## Interactive mode and built-in apps

Run with no arguments to start the wizard:

```sh
nix run .#default
```

The wizard asks for the action (build, install or update), the template (builtin or custom), the branch for a custom template, the builtin user and hostname, sizes, output and optionally the USB device. Before installing or updating it asks you to type the device path to confirm.

The flake exposes `apps.build`, `apps.install`, `apps.update` and `apps.default`. The README also states that the image carries `ojuny-liveimg` and an `ojuny-liveimg-tui` desktop entry that runs the no-argument wizard through `pkexec`.

## Branch selection

Keep one fork of the template and one branch per device so each device builds from its own hostname, users and packages.

```sh
nix run .#build -- \
  --template github:you/ojuny-template \
  --branch device/laptop \
  --output ~/images/laptop.img
```

For `github:` and `gitlab:` references the branch is appended to the reference, so `github:you/ojuny-template` becomes `github:you/ojuny-template/device/laptop`. For `git+`, `git://`, `http`, `https`, `ssh` and `git@` references it is added as a `ref` query parameter. `--branch` requires a template, and it does not apply to `path:`, `file:` or other local template references; use a git reference instead.

For a custom git template the interactive wizard runs `git ls-remote --heads` and lists the repository branches. Pick one by number or name, or type another branch. Leave it empty to use the template's default branch.

## Install

```sh
sudo nix run .#install -- \
  --device /dev/sdX \
  --image ojuny-liveimg.img \
  --size 32G \
  --yes
```

Install requires root and `--yes`. It checks that the target is a USB whole disk, is not read-only, has no mounted partitions, is not the root disk and is not the live boot medium, then checks that the disk is large enough for the selected layout. It writes the image with `dd` using a 4M block size and `conv=fsync`, writes a temporary disko disk configuration for the same GPT layout and runs `disko --mode format` to create and format `ojuny-home`. After a udev settle and sync it mounts the home partition, writes a `.ojuny-liveimg` marker containing the root and home sizes, and unmounts it.

`--force` is accepted by the install parser but is not read by the implementation.

## Device checks

List USB disks that have `ojuny-os` or `ojuny-home` partition labels:

```sh
nix run .#default -- list
```

Inspect a device and its partitions:

```sh
nix run .#default -- status --device /dev/sdX
```

The validator requires a whole block device, not a partition. It rejects mounted disks and partitions, read-only disks, the disk backing `/`, and the live medium mounted at `/iso`, `/nix/.ro-store` or `/nix/store`. Install and update validate that the device is USB; `status` does not require USB.

## Update

```sh
sudo nix run .#update -- \
  --device /dev/sdX \
  --image ojuny-liveimg.img \
  --size 32G \
  --root-size 32G \
  --yes
```

Update requires root and `--yes`. It validates the USB device, mounts the home partition read-only and requires the `.ojuny-liveimg` marker, then attaches the image with `losetup -Pf`. It compares the size of each image partition 1 through 3 with the matching target partition, copies each with `dd` using `conv=fsync`, syncs, and detaches the loop device. The GPT and home partition are not written.

Use the same `--root-size` as the installed stick. A partition size mismatch stops the update before copying.

## Sizing

- `--size` is the total planned layout and has a 16G minimum.
- `--root-size` sets the OS root partition and has an 8G minimum.
- `--home-size` sets the home partition and has a 2G minimum.
- Sizes accept bare bytes or `K`, `M`, `G`, `T` and `P` suffixes in powers of 1024.
- The ESP takes 4G and the BIOS boot partition takes 1M from the layout.
- Without an explicit split, root is half of the usable space with an 8G floor, rounded up to a whole GiB, and home takes the remainder with a 2G floor.
- If only `--root-size` is given, home takes the remainder. If only `--home-size` is given, root takes the remainder.
- If `--size` is omitted, both `--root-size` and `--home-size` are required.
- Explicit sizes must fit inside `--size`.

## Template contract

The template must declare a NixOS module named `flake.modules.nixos.liveimg-base`, for example in `modules/backend/liveimg.nix`. `lib/mk-image.nix` reads that module directly. When it is missing, evaluation stops with a named error pointing at the contract document; there is no fallback to older install layouts.

The module should import the modules that define the configured system: configuration, networking, desktop, applications, users, updates and the first-boot wizard. It should exclude modules that describe the build host or the ordinary install layout:

- `system-hardware`
- `system-hardware-quirks`
- `system-facter` (import `system-facter-backend` instead so the `ojuny.hardware.gpu` options exist; the generic GPU mode forces `hardware.facter.reportPath = null`)
- `system-bootloader`
- `system-bootloader-limits`
- `system-secureboot`
- `system-multiboot-backend`
- `system-recovery-backend`
- `system-bootorder`

Include `system-hardware-profile` for the `ojuny.hardware.detected*` option declarations. The live image layer supplies filesystems, bootloader, portable hardware and impermanence on top of `liveimg-base`. The template's `liveimg-base` pins its own safe defaults, such as `ojuny.gpu = lib.mkForce "generic"` and `ojuny.patches = lib.mkForce true`. The generic GPU mode uses Mesa and `modesetting` without the software environment, facter detection or a facter report path.

## Multi-architecture

The flake declares `x86_64-linux` and `aarch64-linux`, and exposes the image, CLI and apps for both. The build selects the host architecture by default. Building for the other architecture uses the normal Nix cross or remote-builder path. The template and its packages must support the target system; evaluation stops with the package that does not.

## Limits

- The mechanism document marks the implementation in progress as of 2026-12-13. Python tests run in the package check, but no end-to-end USB build, install or update run is recorded.
- The OS root partition size is fixed at first install, and an update must use the same `--root-size`.
- Updating the USB stick that the machine booted from is not possible; run the updater from a host system or a second live medium.
- Package installs and system changes outside `/home` and `/var/lib/nixos` are transient because `/` is tmpfs and the store uses a temporary overlay.
- The builtin template requires a user; a custom template keeps its own user unless user flags are passed.
- `--branch` cannot select a branch on `path:`, `file:` or local template references.
- `--force` is parsed by install and update but has no effect in the current code.
- Install and update require root and `--yes`. The device checks refuse internal disks, mounted disks, read-only disks, the root disk and the live boot medium, but the target still needs to be identified carefully before writing.

## Sources

- [ojuny-liveimg README](https://github.com/ojuny-project/ojuny-liveimg#readme)
- [Storage and runtime mechanism](https://github.com/ojuny-project/ojuny-liveimg/blob/main/docs/mechanism.md)
- [Template contract](https://github.com/ojuny-project/ojuny-liveimg/blob/main/docs/template-contract.md)
- [Image builder](https://github.com/ojuny-project/ojuny-liveimg/blob/main/lib/mk-image.nix)
- [CLI and Python modules](https://github.com/ojuny-project/ojuny-liveimg/tree/main/packages/ojuny-liveimg/src/ojuny_liveimg)
- [Ojuny template flake module contract](https://github.com/ojuny-project/ojuny-template/blob/main/docs/12-flake-module-contract.md)
