# Console hardware

> Status: implemented in the console template for x86_64-linux. No hardware test run is recorded, the template is not hardware-tested, and no version is tagged.

## What this covers

What the living-room console template provides for hardware: its generated
hardware and bootloader modules, the Hardware profile and `nixos-hardware`
lookup, facter and GPU handling, the console display and upscaling controls,
controller support and the EACv2 boot mode. It targets a TV, a controller and
one local account, and it has no desktop session.

## Generated hardware and profile files

The console template keeps system pages under `modules/05-system/` and backend
modules under `modules/backend/05-system/`. Its flake supports
`x86_64-linux` only and pins the `nixos-hardware` input.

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
  present in the console repository; the mainline coverage document is the
  reference copy of the shared table.
- `modules/backend/05-system/09-facter-backend.nix` exposes the same hardware
  detection options as mainline and sets `hardware.facter.reportPath` when
  `modules/facter.json` exists.
- `modules/backend/05-system/10-hardware-profile.nix` carries the same 145-row
  profile table and 42-entry GPU ownership table as mainline, mirrored in
  `scripts/regenerate-hardware.py`. The states and selection rules are the same:
  `auto` follows the facter report, `tested` and `untested` rows are selected,
  and `unsupported` or `unmatched` machines get no import.
- `modules/backend/05-system/device-quirks.nix` contains the same four local
  `ojuny-` profiles as mainline.
- `modules/backend/00-hardware-quirks.nix` starts as an empty
  `system-hardware-quirks` module and is rewritten by the profile generator.

The console variant of `scripts/generate-hw.sh` adds target-root and boot
overrides on top of the shared generator: `OJUNY_TARGET_ROOT`,
`OJUNY_BOOTLOADER`, `OJUNY_BOOT_DEVICE` and `OJUNY_EXTRA_BOOT_CONFIG`. It can
generate for a mounted target, removes the temporary configuration and hardware
files it created under that target, detects UEFI systemd-boot or BIOS GRUB,
writes the split `/efi` and XBOOTLDR settings when applicable, adds LUKS parent
UUID lines, runs `nixos-facter` to write `modules/facter.json`, and adds imports.

The flake's `nix run .#regenerate-hardware` packages
`scripts/regenerate-hardware.py`, the same full script as mainline. It supports
`--root`, `--target-root`, `--firmware`, `--boot-device`,
`--extra-boot-config`, `--profile` and `--profile-only`. `--profile-only`
rewrites only the discovered quirks module from the selected or detected
profile; a full run requires root. The repository also carries a shell wrapper
`scripts/regenerate-hardware.sh` that forwards target-root and boot arguments
to `generate-hw --force`. After a profile or hardware change, apply it with
`sudo ojuny rebuild boot` to make it the boot default, or `sudo ojuny rebuild`
to switch the running system.

## Display and upscaling hardware settings

The console session runs Steam Big Picture under gamescope. Several hardware
settings are passed to gamescope as flags:

- The Display page (`modules/02-core/01-display.nix`) controls HDR, VRR and
  HDR tone mapping. HDR adds `--hdr-enabled`; VRR adds `--adaptive-sync`.
  Optional HDR controls set inverse tone mapping, SDR gamut wideness, SDR
  content nits, ITM SDR nits and ITM target nits. The page also sets output
  width, height, refresh rate, framerate limit, fullscreen behavior, immediate
  flips, force composition and orientation. Zero values use the display mode.
  HDR and VRR depend on the GPU, kernel, Mesa and display.
- The Upscaling page (`modules/02-core/10-upscaling.nix`) sets the gamescope
  scaler (`auto`, `integer`, `fit`, `fill`, `stretch`), filter (`linear`,
  `nearest`, `fsr`, `nis`, `pixel`, `sgsr`) and sharpness from 0 to 20, default
  2. FSR is AMD FidelityFX Super Resolution 1.0, NIS is NVIDIA Image Scaling,
  and SGSR is Snapdragon Game Super Resolution.
- The System page (`modules/05-system/01-configuration.nix`) has the same
  kernel choices as mainline, including `facter` and
  `Derived Minimal (Experimental)`. `facter` uses the detected profile kernel
  with LTS fallback.

## Controllers

The Controllers page (`modules/02-core/03-controllers.nix`) and its backend
expose:

- Steam controller support, on by default, which installs the Steam hardware
  udev rules and enables controller input in Steam.
- The Xbox wireless driver `xpadneo`, off by default, for Xbox One and Xbox
  Series controllers over Bluetooth. Wired USB and most other controllers work
  without it.
- Rumble attenuation from 0 to 100 percent, visible when xpadneo is on.
- Steam Input on Wayland, which loads the extest library so Steam Input
  translates X11 input events to uinput on Wayland.
- Extra udev rules for controller workarounds.

Bluetooth pairing can use the Bluetooth page, the Bluetooth manager in Big
Picture, or `bluetoothctl`. Steam Input maps the controller for Big Picture and
games.

## Anti-cheat and the EACv2 boot mode

The Anti-cheat page has runtime preparation for all anti-cheat games and an
optional EACv2 boot mode. Runtime preparation sets unprivileged user namespaces,
32-bit graphics libraries, `vm.max_map_count`, and an optional `PROTON_LOG`
switch. Steam-side steps such as installing the Proton EasyAntiCheat and
BattlEye runtimes remain manual. The page does not install EAC or BattlEye, and
a game only works on Linux when its developer enables Linux support.

The **EACv2 boot mode** switch installs the CachyOS signed kernel and signed
systemd-boot through the `nix-cachyos-kernel` input and creates an `eac-gaming`
specialisation; the normal boot entry keeps the regular kernel. It requires
UEFI x86_64 with Secure Boot, TPM 2.0 and IOMMU enabled, systemd-boot, measured
boot, and a trusted CachyOS EAC CA. The page stages
`/var/lib/sbctl/keys/custom/cachyos-eac-ca.der` but does not enroll it; key
enrollment is a manual operation with a recovery path. Lanzaboote is disabled
while EACv2 is on. Only the signed CachyOS NVIDIA, Realtek r8125 and ZFS modules
are supported in that boot; unsigned DKMS and arbitrary out-of-tree modules are
not. NVIDIA Turing or newer should use the open module and Maxwell, Pascal and
Volta the proprietary module; leave `hardware.nvidia.package` unset.

## Limits

The console template is x86_64-linux only and is not hardware-tested. HDR, VRR
and gamescope scaling depend on the GPU, kernel, Mesa and display. The console
repository does not ship a `docs/hardware-coverage.md` file even though the
Hardware profile menu points to it, and its profile rows are untested like the
mainline table. The profile table, GPU ownership and kernel selection carry the
same limits as mainline: SMBIOS matching, a partial ownership table, root needed
for a full regeneration and an experimental local kernel. The EACv2 boot mode is
experimental, requires systemd-boot on x86_64, cannot enroll firmware keys for
you, and does not guarantee that any game runs. The template does not target
handheld-specific hardware support and has no desktop session or multi-user
console mode.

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
