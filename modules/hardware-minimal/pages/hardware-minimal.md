# Minimal hardware

> Status: implemented as the bare starter. Static template checks exist; no VM boot or hardware install is recorded in the repository.

## What this covers

The hardware and bootloader generation in `ojuny-minimal-template` and what is
deliberately absent. The shared generation and facter rules are on the
`Hardware configuration` page in the `hardware` module.

## Generated hardware module

The minimal template has a flat `modules/` tree. Its generated hardware and
bootloader module is `modules/00-hardware.nix`:

- `flake.modules.nixos.system-hardware` sets a default root filesystem on
  `/dev/sda1` with ext4.
- `flake.modules.nixos.system-bootloader` enables GRUB by default with
  `/dev/sda` in `boot.loader.grub.devices`.

Both are `lib.mkDefault` defaults so a generated configuration replaces them
without conflict. The shared `scripts/generate-hw.sh` rewrites this module and
adds both module names to `host-imports`.

`modules/minimal-system.nix` imports `system-configuration`,
`system-networking`, `system-hardware`, `system-bootloader` and `users` into
`host-imports`. `modules/00-host.nix` defines two hosts:
`flake.nixosConfigurations.ojuny` for `x86_64-linux` and
`flake.nixosConfigurations.ojuny-aarch64` for `aarch64-linux`. The flake
supports both systems and uses `flake-parts` and `import-tree`.

## Hardware and bootloader generation

`scripts/generate-hw.sh` is the shared target-root capable generator.
`scripts/regenerate-hardware.sh` is packaged as the flake app
`nix run .#regenerate-hardware`; it exports the matching environment variables
and executes `generate-hw.sh --force` through `OJUNY_GENERATE_HW`. The flake
also exposes `generate-hw`, `setup`, `check`, `generate-user`,
`create-new-system` and `prepare-repo` apps. The generator behavior, target-root
options and facter handling are on the `Hardware configuration` page in the
`hardware` module.

## What is absent

The minimal starter is intentionally small. It has no `nixos-hardware` flake
input, no hardware profile table, no facter page or backend, no GPU layout
detection or variant table, no `device-quirks.nix`, no
`system-hardware-quirks` module, no kernel dropdown and no settings GUI. The
shared generator still writes `modules/facter.json`, but no module in the
minimal template reads it and no `hardware.facter.reportPath` is set.

There is no `regenerate-hardware.py` and no `--profile` or `--profile-only`
option. The README leaves desktops, settings GUIs, applications and patches to
the fork, and the DRAFT lists VM boot and installer-driven install checks as
left to the consuming product.

## Limits

Shared limits are on the `Hardware configuration` page in the `hardware`
module. The checked-in hardware module is a stand-in default, not machine data;
the template does not promise to boot on a machine until `generate-hw` or the
installer has written the target filesystems and bootloader. The repository
records only the static template check and an optional system evaluation after
hardware generation.

## Sources

- [Minimal template README](https://github.com/ojuny-project/ojuny-minimal-template)
- [Minimal template DRAFT](https://github.com/ojuny-project/ojuny-minimal-template/blob/main/DRAFT.md)
- [Minimal hardware module](https://github.com/ojuny-project/ojuny-minimal-template/blob/main/modules/00-hardware.nix)
- [Minimal system module](https://github.com/ojuny-project/ojuny-minimal-template/blob/main/modules/minimal-system.nix)
- [Minimal host module](https://github.com/ojuny-project/ojuny-minimal-template/blob/main/modules/00-host.nix)
- [Minimal generate-hw](https://github.com/ojuny-project/ojuny-minimal-template/blob/main/scripts/generate-hw.sh)
- [Minimal regenerate-hardware wrapper](https://github.com/ojuny-project/ojuny-minimal-template/blob/main/scripts/regenerate-hardware.sh)
- [Minimal flake](https://github.com/ojuny-project/ojuny-minimal-template/blob/main/flake.nix)
