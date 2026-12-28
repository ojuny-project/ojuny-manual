# Home server hardware

> Status: implemented in the home server template for x86_64-linux. No full hardware install run is recorded, and there is no hardware profile or GPU selection layer.

## What this covers

How `ojuny-home-server-template` generates hardware and bootloader modules,
writes the facter report, exposes the empty hardware quirks module, and manages
data disks through its Mounts page. It also records what the template does not
implement compared with the mainline profile system.

## Generated hardware files

The home server template keeps server files under `modules/09-server/` and
option backends under `modules/backend/`. Its flake supports `x86_64-linux`
only and does not pin a `nixos-hardware` input.

- `modules/09-server/00-hardware.nix` is the generated hardware and bootloader
  module with no `@menu` header. The checked-in defaults are a root filesystem
  on `/dev/sda1` with ext4 and GRUB on `/dev/sda`, both under `lib.mkDefault`.
  `generate-hw` or an installer overwrites the file for the target machine.
- `modules/09-server/00-imports.nix` imports `system-hardware`,
  `system-bootloader`, `system-hardware-quirks` and the other server modules
  into `host-imports`.
- `modules/09-server/00-host.nix` defines
  `flake.nixosConfigurations.ojuny` as an `x86_64-linux` system.
- `modules/backend/00-hardware-quirks.nix` defines an empty
  `system-hardware-quirks` module. Nothing in the template writes a profile
  import into it, and there is no `device-quirks.nix`, hardware profile table,
  facter backend, Hardware profile menu page, GPU variant resolution or kernel
  selector.

## Generation scripts

The template exposes `nix run .#generate-hw` and
`nix run .#regenerate-hardware`, along with `setup`, `prepare-repo` and
`check`.

`scripts/generate-hw.sh` is the target-root capable generator:

- It discovers the hardware and bootloader module through
  `scripts/flake_structure.py`, reuses `/etc/nixos/hardware-configuration.nix`
  or runs `nixos-generate-config --show-hardware-config`, and refuses to
  overwrite without `--force`.
- It supports `OJUNY_TARGET_ROOT`, `OJUNY_BOOTLOADER`, `OJUNY_BOOT_DEVICE` and
  `OJUNY_EXTRA_BOOT_CONFIG` for installer and preparation use.
- It chooses UEFI systemd-boot or BIOS GRUB, records the split `/efi` and
  XBOOTLDR layout when detected, and adds LUKS parent UUID lines for open
  encrypted devices.
- It runs `nixos-facter` with `sudo` when needed and writes
  `modules/facter.json`, keeping the existing report when the probe cannot run.
- It rewrites the module with `system-hardware` and `system-bootloader` and
  adds both names to the host imports.

`scripts/regenerate-hardware.sh` is the packaged `regenerate-hardware` app. It
accepts `--root`, `--target-root`, `--extra-boot-config`, `--firmware` and
`--boot-device`, exports the matching environment variables, and runs
`generate-hw.sh --force` through `OJUNY_GENERATE_HW`. It writes the hardware and
bootloader modules and the facter report. It has no `--profile`,
`--profile-only` or profile selection option. Although the install contract
lists `system-hardware-quirks` as a generated file, the scripts do not populate
that module; it stays empty.

The facter report is written as `modules/facter.json`, but no module in this
template reads it, sets `hardware.facter.reportPath`, or uses it for kernel or
GPU selection. Regenerate hardware with `nix run .#regenerate-hardware`; after
the files are written, apply the system with `sudo ojuny rebuild boot` or
`sudo ojuny rebuild`. Do not edit the generated hardware, bootloader, facter or
quirks files by hand.

## Storage hardware

`docs/storage.md` describes the storage side of the hardware setup:

- Core filesystems stay in the generated hardware module. The Mounts page
  reuses the `mounts` widget to manage additional `fileSystems` entries for
  data disks and network locations, plus periodic `fstrim`, btrfs scrub and
  SMART monitoring.
- The template has no RAID or ZFS pool management. Data disks are mounted
  directly.
- NFS and SMB share pages control exports and Samba shares, with NFS and SMB
  disabled by default in the shares backend. They do not change hardware
  detection.

## Limits

There is no hardware profile table, no `nixos-hardware` input, no facter
consumer, no GPU resolution, no hardware quirks content and no kernel selector.
Auto profile selection and `--profile-only` are not available. The generated
hardware module must be replaced for the target before deployment; the
checked-in module is only a default. The template targets x86_64-linux and does
not manage RAID or ZFS pools. No full end-to-end hardware install run is
recorded in the repository, and the hardware-related heavy paths are only
listed as manual validation.

## Sources

- [Home server template README](https://github.com/ojuny-project/ojuny-home-server-template)
- [Home server install contract](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/docs/install.md)
- [Home server development conventions](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/docs/development.md)
- [Home server storage](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/docs/storage.md)
- [Home server hardware module](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/09-server/00-hardware.nix)
- [Home server host imports](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/09-server/00-imports.nix)
- [Home server hardware quirks](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/backend/00-hardware-quirks.nix)
- [Home server generate-hw](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/scripts/generate-hw.sh)
- [Home server regenerate-hardware wrapper](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/scripts/regenerate-hardware.sh)
