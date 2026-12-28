# Modular server hardware

> Status: implemented in the modular server base for x86_64-linux. No hardware install run is recorded, and the hardware layer has no profile or GPU selection.

## What this covers

What `ojuny-modular-server` carries for hardware: its generated hardware and
bootloader module, the empty hardware quirks module, the shared generator apps,
data mounts and the base platform limits. The modular server copies its core
from the home server template and adds the server-modules engine; the hardware
layer remains generation only.

## Generated hardware files

The modular server keeps host files under `modules/09-server/` and backends
under `modules/backend/`. Its flake supports `x86_64-linux` only and does not
include a `nixos-hardware` input.

- `modules/09-server/00-hardware.nix` defines `system-hardware` with a default
  root filesystem on `/dev/sda1` using ext4, and `system-bootloader` with GRUB
  on `/dev/sda`. Both use `lib.mkDefault`. The file has no `@menu` header and
  is replaced by the generator for a target machine.
- `modules/09-server/00-imports.nix` imports `system-hardware`,
  `system-bootloader`, `system-hardware-quirks`, the core server pages and the
  server-modules engine. The current host imports do not import a hardware
  profile or facter page.
- `modules/09-server/00-host.nix` defines
  `flake.nixosConfigurations.ojuny` as an `x86_64-linux` system.
- `modules/backend/00-hardware-quirks.nix` is an empty
  `system-hardware-quirks` module. The template has no `device-quirks.nix`, no
  hardware profile table, no facter backend or Hardware profile menu page, no
  GPU variant resolution and no kernel selector.

## Generation scripts

The base exposes the same preparation apps as the home server template:
`generate-hw`, `prepare-repo`, `regenerate-hardware`, `setup`, `check`,
`generate-user` and `create-new-system`.

`scripts/generate-hw.sh` discovers the hardware and bootloader module through
`scripts/flake_structure.py`, then writes both from
`/etc/nixos/hardware-configuration.nix` or
`nixos-generate-config --show-hardware-config`. It supports
`OJUNY_TARGET_ROOT`, `OJUNY_BOOTLOADER`, `OJUNY_BOOT_DEVICE` and
`OJUNY_EXTRA_BOOT_CONFIG`, selects UEFI systemd-boot or BIOS GRUB, records the
split `/efi` and XBOOTLDR layout when present, adds LUKS parent UUID lines, runs
`nixos-facter` with `sudo` when needed to write `modules/facter.json`, and adds
the hardware and bootloader module names to the host imports. It refuses to
overwrite without `--force`.

`scripts/regenerate-hardware.sh` is the flake's `regenerate-hardware` app. It
accepts `--root`, `--target-root`, `--extra-boot-config`, `--firmware` and
`--boot-device`, exports the matching variables and executes
`generate-hw.sh --force` through `OJUNY_GENERATE_HW`. It writes the hardware
and bootloader modules and the facter report. It has no `--profile`,
`--profile-only` or profile selection option, and it does not write an import
into the quirks module. The quirks module stays empty.

The facter report is written to `modules/facter.json` by the generator but is
not read by any module in this base, and `hardware.facter.reportPath` is not
set. Regenerate hardware with `nix run .#regenerate-hardware`; apply the
result with `sudo ojuny rebuild boot` or `sudo ojuny rebuild`. Generated
hardware, bootloader, facter and quirks files must not be edited by hand.

## Storage and platform

The storage design in `docs/design/01-base-server.md` gives the mounts page
control of `fileSystems` and protected mount points, while shares manage NFS
exports and SFTP access. NFS and SFTP are disabled by default. Core filesystems
stay in the generated hardware module. There is no backup module or
`ojuny.backup` option in this base, and no RAID or ZFS pool manager is
documented.

The modular server targets one headless x86_64 server. It has no
high-availability cluster, no public multi-tenant hosting and no hardware
profile selection. The server-modules pages installed under `modules/server/`
configure services and do not change the hardware generator or the profile
layer.

## Limits

The hardware layer is generation only: no profile table, no facter consumer, no
GPU ownership or variant resolution, no device quirk import, no kernel selector
and no hardware settings page. The hardware module is a default stand-in until
the generator or installer overwrites it for the target. The facter report is
written but unused. `regenerate-hardware` cannot rewrite a profile import
because none exists, so there is no `--profile-only` mode. The base targets
x86_64-linux and records no hardware test run.

## Sources

- [Modular server README](https://github.com/ojuny-project/ojuny-modular-server)
- [Modular server install and first boot](https://github.com/ojuny-project/ojuny-modular-server/blob/main/docs/install.md)
- [Base server design](https://github.com/ojuny-project/ojuny-modular-server/blob/main/docs/design/01-base-server.md)
- [Modular server hardware module](https://github.com/ojuny-project/ojuny-modular-server/blob/main/modules/09-server/00-hardware.nix)
- [Modular server host imports](https://github.com/ojuny-project/ojuny-modular-server/blob/main/modules/09-server/00-imports.nix)
- [Modular server hardware quirks](https://github.com/ojuny-project/ojuny-modular-server/blob/main/modules/backend/00-hardware-quirks.nix)
- [Modular server generate-hw](https://github.com/ojuny-project/ojuny-modular-server/blob/main/scripts/generate-hw.sh)
- [Modular server regenerate-hardware wrapper](https://github.com/ojuny-project/ojuny-modular-server/blob/main/scripts/regenerate-hardware.sh)
