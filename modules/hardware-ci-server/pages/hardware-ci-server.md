# CI server hardware

> Status: implemented in the CI server template. Static checks exist; the heavy hardware, KVM and network tests are listed as manual and are not run in the static verification pass.

## What this covers

How `ojuny-ci-server` generates its hardware and bootloader modules, why its
`regenerate-hardware` applet differs from the desktop templates, what the
documented sizing and storage requirements are, and how the x86_64 host runs
the aarch64 builder guest.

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
shape. It discovers the hardware module through `scripts/flake_structure.py`,
reuses `/etc/nixos/hardware-configuration.nix` or runs
`nixos-generate-config --show-hardware-config`, chooses UEFI systemd-boot or
BIOS GRUB, records the split `/efi` and XBOOTLDR layout when present, adds LUKS
parent UUID lines, runs `nixos-facter` with `sudo` when available to write
`modules/facter.json`, and adds the hardware and bootloader names to the host
imports. It accepts `--force`; it does not take `--profile`, `--profile-only`,
or target-root environment overrides. The facter report it writes is not read
by any module in the CI template.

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
- It does not run `nixos-facter`, write `facter.json`, select a hardware
  profile, write a quirks import or accept `--profile-only`.

The README describes `prepare-repo` and `regenerate-hardware` as the
installer-facing applets, and `nix-connect` expects both apps to exist before it
treats the flake as an Ojuny template. Regenerate hardware with
`nix run .#regenerate-hardware -- --root <path> ...`; apply a written system
with `sudo ojuny rebuild boot` or `sudo ojuny rebuild`. Do not edit the
generated hardware module by hand.

## Sizing and platform requirements

`docs/sizing.md` and the README give the hardware guidance:

- Minimum: 4 CPU cores, 16 GiB RAM, 256 GiB local SSD and wired LAN. This is
  enough for the fast and Nix checks and a small VM test set.
- Recommended: 8 or more CPU cores, 32 GiB RAM or more, 1 TiB NVMe local
  storage and wired LAN with a local cache peer. The offline ISO jobs are
  disk-heavy and the build needs store space for their closure.
- VM tests need KVM and enough RAM for the guests; the acceptance run uses a
  graphical VM and is the heaviest single job.
- PSI support at `/proc/pressure` is required for the dynamic builder
  scheduler. Without it, the builder falls back to `load1Threshold`, which does
  not scale with core count.
- Keep at least 20 percent free on the local disk. `minimumDiskFree` stops the
  queue runner and `minimumDiskFreeEvaluator` stops the evaluator when the
  store is low. The builder also has store and build-directory thresholds.

Evaluator memory is derived from `MemTotal` when `ci.hydra.evaluatorMemory` is
0, using a total budget of half of memory, between 1 and 4 workers and a
64 GiB per-worker cap. The static evaluator configuration pins
`max_concurrent_evals` to 1 in `evaluatorSettings`, so one evaluation can use
the full derived budget. A positive `evaluatorMemory` in MiB pins the value and
skips the boot-time generator.

## Storage

The default is a single local disk. Artifacts use `ci.storage.artifactsPath`,
default `/var/lib/ojuny-ci/artifacts`, owned by the `ojuny-ci` system user. The
Nix store and PostgreSQL stay on local block storage.

Optional filesystems are added through `ci.storage.mounts` with `path`,
`device`, `fsType`, `options` and `enable`. The table supports local data
disks, NFS, SMB and GlusterFS. Network filesystems are rejected on `/nix`,
`/var/lib/postgresql` and `/var/lib/hydra`; those paths must stay on local
block storage. The Mounts page in the web GUI edits the same table.

## Host and aarch64 builder

The flake defines three hosts from `modules/00-host.nix`:

- `ci` is the x86_64-linux server and the primary CI host.
- `ci-aarch64` is an aarch64-linux build of the same server configuration.
- `ci-aarch64-builder` is the aarch64 guest that advertises
  `aarch64-linux` jobs to Hydra.

The x86_64 host `ci` always sets
`boot.binfmt.emulatedSystems = [ "aarch64-linux" ]`, which registers QEMU user
emulation and adds the extra platform to Nix, and it pins
`ci.builder.systems` to `[ "x86_64-linux" ]` so the local builder does not
advertise aarch64. `ci.jobs.systems.aarch64.enable` defaults to false and gates
the guest service and aarch64 jobsets. Because the guest closure is aarch64,
the first generation must be built and activated with the option off to
register binfmt; the next generation can then build the guest closure under
emulation. Later rebuilds reuse the cached store paths.

When enabled, the `ci-aarch64-builder` service starts the generated NixOS VM
runner. The runner requests `accel=kvm:tcg`; on an x86_64 host it uses TCG,
which has no KVM and is much slower than native execution. The guest:

- Uses 4 vCPU, 8192 MiB RAM and a 50 GiB disk image at
  `/var/lib/ci-aarch64-builder/nixos.qcow2`.
- Uses QEMU user-mode networking with static addresses `10.0.2.15/24`, gateway
  `10.0.2.2` and nameserver `10.0.2.3`. It connects to the queue runner gRPC
  listener on host loopback `127.0.0.1:50051` through the SLiRP alias
  `10.0.2.2:50051`, so no gRPC port is opened on the LAN.
- Advertises `aarch64-linux` and no features. Its builder has `maxJobs = 2`
  and `buildCores = 0`, meaning all guest cores.
- Uses an overlay of the host store with the writable upper layer on the guest
  disk image, not tmpfs, and runs daily Nix GC for paths older than seven days.
- Runs the QEMU `i6300esb` watchdog with a one-minute runtime watchdog and
  `panic=10`, and the host unit is capped at 400 percent CPU, 9216 MiB memory
  and `Nice = 10`.
- Is watched by `ojuny-aarch64-builder-health.timer`; after a five-minute
  startup grace period, it restarts the VM when Hydra reports the builder
  missing, its last ping is older than two minutes, or it runs more jobs than
  its maximum, after ten minutes in the failing state.

The aarch64 jobsets are separate from x86_64 and should not be enabled until
the builder is online.

## Limits

The CI template has no hardware profile table, facter consumer, GPU resolution,
device quirks or kernel selector, and its `regenerate-hardware` applet has no
profile mode. The generated hardware module is a default stand-in until setup or
the installer overwrites it. The heavy hardware, KVM and network tests in
`docs/heavy-testing.md` are not run in the static verification pass, and no
hardware install run is recorded. The aarch64 guest runs under TCG without KVM,
is much slower than a native builder, and needs the two-generation binfmt
bootstrap when enabled. Remote Hydra builders are not configured over SSH by
this template.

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
