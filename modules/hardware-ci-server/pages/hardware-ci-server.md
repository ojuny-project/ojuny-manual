# CI server hardware

> Status: implemented in the CI server template. Static checks exist; no hardware install run is recorded.

## What this covers

How `ojuny-ci-server` generates its hardware and bootloader modules, why its
`regenerate-hardware` applet differs from the desktop templates, and which hosts
and hardware requirements it defines. The shared generation and facter rules
are on the `Hardware configuration` page in the `hardware` module. Storage
options are on the `CI server settings` page in the `ci-server` module; the
aarch64 builder is on the `CI server operations` page in the `ci-server` module.

## Generated hardware files

The CI server keeps flake modules under `modules/` and option pages under
`nixos/`. Its host imports in `modules/default.nix` include `system-hardware`
and `system-bootloader`.

- `modules/00-hardware.nix` is a stand-in module for template evaluation. It
  defines `system-hardware` with a root filesystem on
  `/dev/disk/by-label/nixos` (ext4), `/boot` on `/dev/disk/by-label/boot`
  (vfat) and an empty `swapDevices` list, and `system-bootloader` with
  systemd-boot and `boot.loader.efi.canTouchEfiVariables`. The source comment
  says setup and the installer overwrite it with target hardware and
  bootloader.
- There is no hardware profile table, `nixos-hardware` input, Hardware profile
  menu page, facter backend or consumer, `device-quirks.nix`, quirks module,
  GPU variant resolution or kernel selector in the template.

## Generation scripts and apps

The template exposes `generate-hw`, `regenerate-hardware`, `prepare-repo`,
`setup`, `check`, `generate-user` and `create-new-system`.

`scripts/generate-hw.sh` is used by setup and follows the desktop generator
shape. It accepts `--force`; it does not take `--profile`, `--profile-only`, or
target-root environment overrides. Shared generation and facter behavior is on
the `Hardware configuration` page in the `hardware` module.

`scripts/regenerate-hardware.py` is the applet installers call. It is simpler
and CI-specific:

- `--root` is required and must contain a `modules` directory.
- `--target-root` defaults to `/`; when not `/`, it adds `--root` to
  `nixos-generate-config`.
- `--firmware` accepts `efi`, `bios` or `none`, defaulting to `efi`.
  `--boot-device` is required for `bios`. `--extra-boot-config` appends lines
  from a file to the bootloader module.
- It runs `nixos-generate-config --show-hardware-config`, then overwrites
  `modules/00-hardware.nix` with `system-hardware` and `system-bootloader`.
- It does not run `nixos-facter` or write `facter.json`.

The README describes `prepare-repo` and `regenerate-hardware` as the
installer-facing applets, and `nix-connect` expects both apps to exist before it
treats the flake as an Ojuny template. Run the applet through
`nix run .#regenerate-hardware -- --root <path>` with the CI options above.

## Hosts and requirements

The flake defines three hosts from `modules/00-host.nix`: `ci` is the
x86_64-linux server and primary CI host, `ci-aarch64` is an aarch64-linux build
of the same server configuration, and `ci-aarch64-builder` is the aarch64 guest
that advertises `aarch64-linux` jobs to Hydra. The builder behavior, bootstrap
and limits are on the `CI server operations` page in the `ci-server` module.

The sizing guidance in `docs/sizing.md` is summarized on the `CI server
template` page in the `ci-server` module. Option defaults for disk free
thresholds, evaluator memory and builder scheduling are on the `CI server
settings` page in the `ci-server` module. The local host needs KVM for VM tests,
PSI support at `/proc/pressure` for the dynamic builder scheduler and at least
20 percent free local disk for the queue and evaluator thresholds.

## Limits

Shared limits are on the `Hardware configuration` page in the `hardware`
module. The heavy hardware, KVM and network tests in `docs/heavy-testing.md` are
listed as manual and are not run in the static verification pass.

## Sources

- [CI server README](https://github.com/ojuny-project/ojuny-ci-server)
- [CI server sizing](https://github.com/ojuny-project/ojuny-ci-server/blob/main/docs/sizing.md)
- [CI server storage](https://github.com/ojuny-project/ojuny-ci-server/blob/main/docs/storage.md)
- [CI server setup](https://github.com/ojuny-project/ojuny-ci-server/blob/main/docs/setup.md)
- [CI server heavy testing](https://github.com/ojuny-project/ojuny-ci-server/blob/main/docs/heavy-testing.md)
- [CI server hardware module](https://github.com/ojuny-project/ojuny-ci-server/blob/main/modules/00-hardware.nix)
- [CI server generate-hw](https://github.com/ojuny-project/ojuny-ci-server/blob/main/scripts/generate-hw.sh)
- [CI server regenerate-hardware](https://github.com/ojuny-project/ojuny-ci-server/blob/main/scripts/regenerate-hardware.py)
- [CI server host definitions](https://github.com/ojuny-project/ojuny-ci-server/blob/main/modules/00-host.nix)
- [CI server aarch64 builder](https://github.com/ojuny-project/ojuny-ci-server/blob/main/modules/10-aarch64-builder.nix)
