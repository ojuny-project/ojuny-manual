# Home server hardware

> Status: implemented in the home server template for x86_64-linux. No full hardware install run is recorded.

## What this covers

How `ojuny-home-server-template` wires hardware and bootloader generation, the
facter report and the empty hardware quirks module. The shared generation and
facter rules are on the `Hardware configuration` page in the `hardware` module.
Data mounts and shares are on the `Storage` page in the `homeserver` module and
the `Storage and mounts` page in the `storage` module.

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
  import into it. There is no `device-quirks.nix`, hardware profile table,
  facter backend, Hardware profile menu page, GPU variant resolution or kernel
  selector.

## Generation scripts

The template exposes `nix run .#generate-hw` and
`nix run .#regenerate-hardware`, along with `setup`, `prepare-repo` and
`check`. It carries `scripts/generate-hw.sh` and the packaged
`scripts/regenerate-hardware.sh`, which runs `generate-hw.sh --force` through
`OJUNY_GENERATE_HW` and writes the hardware and bootloader modules and the
facter report. It has no `--profile` or `--profile-only` option. Although the
install contract lists `system-hardware-quirks` as a generated file, the
scripts do not populate that module.

The facter report is written as `modules/facter.json`, but no module in this
template reads it, sets `hardware.facter.reportPath`, or uses it for kernel or
GPU selection.

## Limits

Shared limits are on the `Hardware configuration` page in the `hardware`
module. The checked-in hardware module is only a default and must be replaced
for the target before deployment. The hardware-related heavy paths are only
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
