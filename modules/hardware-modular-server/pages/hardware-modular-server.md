# Modular server hardware

> Status: implemented in the modular server base for x86_64-linux. No hardware install run is recorded.

## What this covers

What `ojuny-modular-server` carries for hardware: its generated hardware and
bootloader module, the empty hardware quirks module, the shared generator apps
and the platform limits. The shared generation and facter rules are on the
`Hardware configuration` page in the `hardware` module. Storage and share
behavior is on the `Modular server` page in the `modular-server` module and the
`Storage and mounts` page in the `storage` module.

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
`generate-user` and `create-new-system`. It carries `scripts/generate-hw.sh`
and the packaged `scripts/regenerate-hardware.sh`, which executes
`generate-hw.sh --force` through `OJUNY_GENERATE_HW` and writes the hardware and
bootloader modules and the facter report. It has no `--profile` or
`--profile-only` option.

The facter report is written to `modules/facter.json` by the generator but is
not read by any module in this base, and `hardware.facter.reportPath` is not
set. The generator behavior and facter rules are on the `Hardware configuration`
page in the `hardware` module.

## Platform limits

Shared limits are on the `Hardware configuration` page in the `hardware`
module. The hardware module is a default stand-in until the generator or
installer overwrites it for the target. The base targets one headless server;
the server-modules pages installed under `modules/server/` configure services
and do not change the hardware generator or the profile layer.

## Sources

- [Modular server README](https://github.com/ojuny-project/ojuny-modular-server)
- [Modular server install and first boot](https://github.com/ojuny-project/ojuny-modular-server/blob/main/docs/install.md)
- [Base server design](https://github.com/ojuny-project/ojuny-modular-server/blob/main/docs/design/01-base-server.md)
- [Modular server hardware module](https://github.com/ojuny-project/ojuny-modular-server/blob/main/modules/09-server/00-hardware.nix)
- [Modular server host imports](https://github.com/ojuny-project/ojuny-modular-server/blob/main/modules/09-server/00-imports.nix)
- [Modular server hardware quirks](https://github.com/ojuny-project/ojuny-modular-server/blob/main/modules/backend/00-hardware-quirks.nix)
- [Modular server generate-hw](https://github.com/ojuny-project/ojuny-modular-server/blob/main/scripts/generate-hw.sh)
- [Modular server regenerate-hardware wrapper](https://github.com/ojuny-project/ojuny-modular-server/blob/main/scripts/regenerate-hardware.sh)
