# Console hardware

> Status: implemented in the console template for x86_64-linux. No hardware test run is recorded, the template is not hardware-tested, and no version is tagged.

## What this covers

The console template hardware wiring: the paths of its generated and profile
modules, its generator differences, its supported system and its unique limits.
The shared generation, profile, facter, GPU and kernel rules are on the
`Hardware configuration` page in the `hardware` module; the profile table and
graphics matrix are on the `Hardware coverage and matrix` page in the `hardware`
module. Hardware-dependent console features are on the `Controllers and Steam`
and `Anti-cheat` pages in the `console` module and the `Console desktop options`
page in the `console-desktop` module.

## Generated hardware and profile files

The console template keeps system pages under `modules/05-system/` and backend
modules under `modules/backend/05-system/`. Its flake supports `x86_64-linux`
only and pins the `nixos-hardware` input.

- `modules/05-system/00-hardware.nix` is the generated hardware and bootloader
  module. It has no `@menu` header and defines `system-hardware` and
  `system-bootloader`. The checked-in version is a default with `/dev/sda1`
  ext4 root, `/dev/sda2` vfat boot and systemd-boot enabled; `generate-hw` or
  the installer overwrites it for the machine.
- `modules/05-system/00-imports.nix` imports `system-hardware`,
  `system-bootloader`, `system-hardware-profile`, `system-facter` and
  `system-hardware-quirks`.
- `modules/05-system/08-facter.nix` is the Hardware profile menu page with
  order 46, category `05-System`, `hidden = false` and the `facter` widget. Its
  description points at `docs/hardware-coverage.md`, but that file is not
  present in the console repository; the shared table is on the `Hardware
  coverage and matrix` page in the `hardware` module.
- `modules/backend/05-system/09-facter-backend.nix` exposes the same hardware
  detection options as mainline and sets `hardware.facter.reportPath` when
  `modules/facter.json` exists.
- `modules/backend/05-system/10-hardware-profile.nix` carries the shared profile
  table and GPU ownership table. The states and selection rules are on the
  `Hardware configuration` page in the `hardware` module; the table contents
  and counts are on the `Hardware coverage and matrix` page in the `hardware`
  module.
- `modules/backend/05-system/device-quirks.nix` contains the local `ojuny-`
  profiles listed under Device quirks on the `Hardware configuration` page in
  the `hardware` module.
- `modules/backend/00-hardware-quirks.nix` starts as an empty
  `system-hardware-quirks` module and is rewritten by the profile generator.

## Generator differences

The console variant of `scripts/generate-hw.sh` adds target-root and boot
overrides on top of the shared generator: `OJUNY_TARGET_ROOT`,
`OJUNY_BOOTLOADER`, `OJUNY_BOOT_DEVICE` and `OJUNY_EXTRA_BOOT_CONFIG`. It can
generate for a mounted target and removes the temporary configuration and
hardware files it created under that target.

The flake's `nix run .#regenerate-hardware` packages
`scripts/regenerate-hardware.py`, the same full script as mainline, with the
shared profile options and the target-root and boot overrides. The repository
also carries a shell wrapper `scripts/regenerate-hardware.sh` that forwards
target-root and boot arguments to `generate-hw --force`. Shared generation,
facter and profile-only behavior is on the `Hardware configuration` page in the
`hardware` module.

## Limits

Shared limits are on the `Hardware configuration` page in the `hardware`
module. The console template is x86_64-linux only and does not target
handheld-specific hardware support. The EACv2 boot mode limits are on the
`Anti-cheat` page in the `console` module.

## Sources

- [Console template README](https://github.com/ojuny-project/ojuny-console-template)
- [Console display module](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/02-core/01-display.nix)
- [Console upscaling module](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/02-core/10-upscaling.nix)
- [Console controllers module](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/02-core/03-controllers.nix)
- [Console hardware module](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/05-system/00-hardware.nix)
- [Console hardware profile page](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/05-system/08-facter.nix)
- [Console anti-cheat document](https://github.com/ojuny-project/ojuny-console-template/blob/main/docs/anti-cheat.md)
- [Console generate-hw](https://github.com/ojuny-project/ojuny-console-template/blob/main/scripts/generate-hw.sh)
- [Console regenerate-hardware](https://github.com/ojuny-project/ojuny-console-template/blob/main/scripts/regenerate-hardware.py)
