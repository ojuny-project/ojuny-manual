# Minimal hardware

> Status: implemented as the bare starter. Static template checks exist; no VM boot or hardware install is recorded in the repository.

## What this covers

The hardware and bootloader generation in `ojuny-minimal-template` and what is
deliberately absent: there is no `nixos-hardware` profile table, no facter
consumer, no GPU resolution, no kernel selector and no hardware settings page.

## Generated hardware module

The minimal template has a flat `modules/` tree. Its generated hardware and
bootloader module is `modules/00-hardware.nix`:

- `flake.modules.nixos.system-hardware` sets a default root filesystem on
  `/dev/sda1` with ext4.
- `flake.modules.nixos.system-bootloader` enables GRUB by default with
  `/dev/sda` in `boot.loader.grub.devices`.

Both are `lib.mkDefault` defaults so a generated configuration replaces them
without conflict. `scripts/generate-hw.sh` discovers the module through
`scripts/flake_structure.py`, refuses to overwrite without `--force`, and
rewrites it with `system-hardware` and `system-bootloader` from the target
machine. It then adds both module names to `host-imports`.

`modules/minimal-system.nix` imports `system-configuration`,
`system-networking`, `system-hardware`, `system-bootloader` and `users` into
`host-imports`. `modules/00-host.nix` defines two hosts:
`flake.nixosConfigurations.ojuny` for `x86_64-linux` and
`flake.nixosConfigurations.ojuny-aarch64` for `aarch64-linux`. The flake
supports both systems and uses `flake-parts` and `import-tree`.

## Hardware and bootloader generation

`scripts/generate-hw.sh` is the same target-root capable generator used by the
other templates:

- It uses `/etc/nixos/hardware-configuration.nix` when present, otherwise it
  calls `nixos-generate-config --show-hardware-config`.
- With `OJUNY_TARGET_ROOT` it runs `nixos-generate-config --root` for the
  target and removes the temporary `configuration.nix` and
  `hardware-configuration.nix` it created there.
- It selects systemd-boot for UEFI and GRUB for BIOS, with
  `OJUNY_BOOTLOADER` and `OJUNY_BOOT_DEVICE` overrides and a fallback prompt.
- It records `/efi` as the ESP and `/boot` as XBOOTLDR when the split layout
  is detected.
- It adds `boot.initrd.luks.devices` lines using the encrypted parent partition
  UUID for open LUKS devices, and appends lines from
  `OJUNY_EXTRA_BOOT_CONFIG` when that file is set.
- It runs `nixos-facter` with `sudo` when available and writes
  `modules/facter.json`. When the probe cannot run it keeps the existing report
  and warns that the profile will be `auto/unmatched`.
- It records the generated file comment that the file must not be edited by
  hand.

`scripts/regenerate-hardware.sh` is packaged as the flake app
`nix run .#regenerate-hardware`. It accepts `--root`, `--target-root`,
`--extra-boot-config`, `--firmware` and `--boot-device`, exports the matching
environment variables, and executes `generate-hw.sh --force` through
`OJUNY_GENERATE_HW`. The flake also exposes `generate-hw`, `setup`, `check`,
`generate-user`, `create-new-system` and `prepare-repo` apps.

## What is absent

The minimal starter is intentionally small. It has no `nixos-hardware` flake
input, no hardware profile table, no facter page or backend, no
GPU layout detection or variant table, no `device-quirks.nix`, no
`system-hardware-quirks` module, no kernel dropdown and no settings GUI. It
writes `modules/facter.json` because that is part of the shared generator
contract, but no module in the minimal template reads it and no
`hardware.facter.reportPath` is set.

There is no `regenerate-hardware.py` and no `--profile` or `--profile-only`
option. A profile cannot be selected in this template because no profile table
or quirks importer exists. The README leaves desktops, settings GUIs,
applications and patches to the fork, and the DRAFT lists VM boot and
installer-driven install checks as left to the consuming product.

After hardware changes, apply them with `sudo ojuny rebuild boot` to make the
new generation the boot default, or `sudo ojuny rebuild` to switch now.

## Limits

The checked-in hardware module is a stand-in default, not machine data; the
template does not promise to boot on a machine until `generate-hw` or the
installer has written the target filesystems and bootloader. The facter report
is written but unused. There is no profile selection, GPU ownership, device
quirk import, kernel selection with facter, hardware settings page or
`--profile-only` mode. The repository records only the static template check
and an optional system evaluation after hardware generation; no full hardware
or installer run is recorded in it.

## Sources

- [Minimal template README](https://github.com/ojuny-project/ojuny-minimal-template)
- [Minimal template DRAFT](https://github.com/ojuny-project/ojuny-minimal-template/blob/main/DRAFT.md)
- [Minimal hardware module](https://github.com/ojuny-project/ojuny-minimal-template/blob/main/modules/00-hardware.nix)
- [Minimal system module](https://github.com/ojuny-project/ojuny-minimal-template/blob/main/modules/minimal-system.nix)
- [Minimal host module](https://github.com/ojuny-project/ojuny-minimal-template/blob/main/modules/00-host.nix)
- [Minimal generate-hw](https://github.com/ojuny-project/ojuny-minimal-template/blob/main/scripts/generate-hw.sh)
- [Minimal regenerate-hardware wrapper](https://github.com/ojuny-project/ojuny-minimal-template/blob/main/scripts/regenerate-hardware.sh)
- [Minimal flake](https://github.com/ojuny-project/ojuny-minimal-template/blob/main/flake.nix)
