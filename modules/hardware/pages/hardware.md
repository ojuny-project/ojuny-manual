# Hardware configuration

> Status: implemented in the mainline desktop and console templates. The profile table has no tested rows, and no hardware test run is recorded in either repository.

## What this covers

The shared hardware layer used by the full Ojuny templates: the generated
hardware and bootloader modules, `facter.json`, automatic and manual
`nixos-hardware` profile selection, GPU variant resolution, device quirks,
`regenerate-hardware`, and kernel selection with the `facter` choice. The
supported model table and graphics combinations are on
[Hardware coverage and matrix](coverage.md).

## Generated files and discovery

Install tools and scripts find generated content by the flake module it
declares, not by a fixed path. `scripts/flake_structure.py` scans for the
module names and uses the fallback paths when no matching module exists.

| Content | Module name | Fallback path |
| --- | --- | --- |
| Hardware and filesystems | `flake.modules.nixos.system-hardware` | `modules/00-hardware.nix` |
| Bootloader | `flake.modules.nixos.system-bootloader` | Same hardware file |
| Hardware quirks and profile import | `flake.modules.nixos.system-hardware-quirks` | `modules/backend/00-hardware-quirks.nix` |
| Host imports | `flake.modules.nixos.host-imports` | `modules/00-imports.nix` |
| Facter report | No module | `modules/facter.json` |

A file with no `@menu` header is not shown in the settings GUI. The generated
hardware, bootloader, facter and quirks files carry no menu header. The
`Hardware profile` page is a normal menu page and the only hardware page in the
settings GUI.

`generate-hw` writes the `system-hardware` and `system-bootloader` modules. It
reuses `/etc/nixos/hardware-configuration.nix` when present, otherwise it calls
`nixos-generate-config --show-hardware-config`. It detects UEFI and writes
systemd-boot, or detects BIOS and writes GRUB. On a split layout with `/efi` as
the ESP and `/boot` as an XBOOTLDR partition it writes the two mount points. It
also adds one `boot.initrd.luks.devices."<mapper>".device` line per open LUKS
device, using the encrypted parent partition UUID. It refuses to overwrite an
existing hardware module unless `--force` is passed, and it adds the module
names to the host imports. The console, minimal, home server and modular server
scripts also accept a target root and an extra boot configuration file.

The full generator is `scripts/regenerate-hardware.py`. It is exposed as
`nix run .#regenerate-hardware`. A full run requires root, calls
`nixos-generate-config`, runs `nixos-facter`, writes the hardware and bootloader
modules, the facter report, the hardware quirks module and the host imports.

For the profile dropdown, `--profile-only` rewrites only the discovered quirks
module and does not require root:

```sh
nix run .#regenerate-hardware -- --profile-only
```

The first run creates the quirks module at the discovered path or the fallback
`modules/backend/00-hardware-quirks.nix`. Stage the file before rebuilding.
After a hardware or profile change, apply it with `sudo ojuny rebuild boot` to
make it the boot default, or `sudo ojuny rebuild` to switch the running system.
`--profile <slug>` forces a profile for one run.

## facter.json

`generate-hw` and `regenerate-hardware` run `nixos-facter` with `sudo` when
needed and write `modules/facter.json`. If the probe cannot run, the existing
report is kept and the script warns that the profile will be `auto/unmatched`.
Because a Git flake only exposes tracked files, `modules/facter.json` stays
tracked in the fork. It is not a generated file to edit by hand.

The hardware profile backend reads `modules/facter.json` at evaluation time
when it exists. It consumes:

- `smbios.system.manufacturer`, `product` and `version` for model and profile
  matching.
- `hardware.graphics_card` for GPU layout, vendor detection, NVIDIA branch,
  legacy Intel detection and PCI bus IDs.
- `hardware.cpu` and `hardware.memory` for the build resource helper that
  derives Nix build jobs, cores and memory limits.

When the report exists, the backend also sets
`hardware.facter.reportPath` to it. When the report is absent, detection reports
model `unknown`, vendor `unknown`, profile `unmatched`, state `unmatched`, GPU
layout `unknown` and source `unknown`. The `facter` widget on the Hardware
profile page reads the report and shows the detected model, profile, coverage
state, effective GPU layout and layout source.

## Profile auto selection

`ojuny.hardware.profile` defaults to `"auto"` on the Hardware profile page
(`modules/07-system/09-facter.nix` in mainline, `modules/05-system/08-facter.nix`
in console). The dropdown has a `facter` widget and its page description tells
you to apply changes with `--profile-only`.

The table in `modules/backend/01-system/10-hardware-profile.nix` (console:
`modules/backend/05-system/10-hardware-profile.nix`) has 145 rows across 25
vendors. Each row names a vendor, a regular expression and a profile
slug. The script mirrors the table, and the hardware profile check fails when
the Nix table, the Python table, the vendor aliases or the coverage document
drift apart.

Selection works as follows:

1. The vendor is derived from `smbios.system.manufacturer` through the alias
   list, for example `asustek` to `asus` and `dynabook` to `toshiba`.
2. The lowercased `smbios.system.product` or `smbios.system.version` must match
   the row's pattern for that vendor.
3. The first matching row wins. The profile slug is the row's profile, adjusted
   by GPU variant resolution when applicable.
4. `ojuny.hardware.detectedModel`, `detectedProfile` and `detectedState` expose
   the result to the page and the system check.

The state values are `tested`, `untested`, `unsupported` and `unmatched`.
`tested` means the profile was built and booted on that model. `untested` means
the profile is offered but has not been verified in the repository. There is no
separate `unverified` state in the code; the not-yet-verified state is spelled
`untested`. `unsupported` means a profile exists but is not selected
automatically or offered in the dropdown. `unmatched` means no table row
matched. Currently 143 rows are `untested`, 2 are `unsupported` (Samsung
NP900X3C and Toshiba Satellite), and none are `tested`.

Automatic selection accepts `tested` and `untested` profiles. An `unsupported`
or `unmatched` machine writes no import and displays that state. A concrete
profile chosen in the dropdown, or passed as `--profile <slug>`, is a manual
override and is honoured even when detection fails. The script rejects a slug
that is not in the known profile set.

The generated module is `system-hardware-quirks`. Its checked-in default in
`modules/backend/00-hardware-quirks.nix` declares an empty module. The generator
writes:

```nix
imports = [ inputs.nixos-hardware.nixosModules.<slug> ];
```

or, for a slug that starts with `ojuny-`:

```nix
imports = [ self.modules.nixos.<slug> ];
```

When no profile is selected, it writes `imports = [ ];`. The `ojuny-` profiles
implement local quirks where no upstream `nixos-hardware` profile exists. The
mainline and console templates carry the `nixos-hardware` flake input.

## GPU variant resolution

The graphics section of the facter report drives more than the Graphics page.
`detect` classifies each `hardware.graphics_card` entry by vendor name or PCI
hex ID:

- Intel: vendor name contains `intel` or hex `8086`.
- AMD: hex `1002` or `1022`, or an AMD or ATI vendor name.
- NVIDIA: vendor name contains `nvidia` or hex `10de`.

It derives one layout: `intel`, `amd`, `nvidia`, `hybrid-intel-nvidia`,
`hybrid-amd-nvidia`, `hybrid-intel-amd` or `unknown`. A system with all three
vendors, or with no recognised card, is `unknown`. It also computes:

- The NVIDIA driver branch from the PCI device ID: Fermi selects `legacy_390`,
  Kepler selects `legacy_470`, and everything else selects `production`.
- `legacyIntel` from the PCI device ID prefixes for pre-Broadwell Intel
  graphics. Those cards select the legacy i965 VA-API stack and software GL.
- PCI bus IDs from `sysfs_bus_id`, with defaults `PCI:0:2:0` for Intel,
  `PCI:5:0:0` for AMD and `PCI:5:0:0` for a discrete card.
- `source`, which is `facter` when the report has `graphics_card` and
  `unknown` otherwise.

`gpuProfiles` records the profiles whose upstream module owns GPU settings. It
has 42 entries. Each entry sets `owns = true` and lists `variants`, each with a
layout and an optional replacement profile slug. Automatic detection picks the
variant whose layout matches the detected layout, falling back to the first
variant. For example, `dell-xps-15-7590` with a hybrid layout resolves to
`dell-xps-15-7590-nvidia`, and `asus-zephyrus-ga402x-amdgpu` with a hybrid
layout resolves to `asus-zephyrus-ga402x-nvidia`. The parenthesised suffix on
the base slug of several ASUS and Lenovo entries is part of the upstream slug,
and variant lookup still uses the table key.

`resolveGpuProfile` returns the effective profile, whether it is managed, the
layout and the detection fields. `09-facter-backend.nix` exposes them as
`ojuny.hardware.gpu.detected`, `managed`, `source`, `legacyIntel`,
`nvidiaBranch` and `busIds`.

A managed profile owns its video drivers, PRIME bus IDs and VA-API packages.
The Graphics backend stops emitting those definitions when `managed` is true and
the Graphics page hides the manual GPU vendor selector. The template also emits
non-managed graphics settings at default priority, so a profile definition wins
even when the model has no `gpuProfiles` entry. The table decides the effective
layout and managed state; it is not required for package ownership.

The Graphics page's `auto` target reads `ojuny.hardware.gpu.detected`. The
`hardware.graphics_card` key is optional, so a machine without a classified PCI
display controller resolves to `unknown` and then to `none`. The concrete
targets `intel`, `amd`, `nvidia`, the three hybrid targets, `generic` and
`none` remain manual overrides when no profile owns the GPU. `generic` forces
the report path off and uses Mesa and modesetting without software rendering;
`none` enables software rendering.

## Device quirks

Beyond the profile import, `device-quirks.nix` defines four local `ojuny-`
profile modules:

| Profile slug | Quirk |
| --- | --- |
| `ojuny-asus-expertbook-b9406` | Kernel parameters `xe.enable_panel_replay=0` and `xe.enable_dpcd_backlight=1`, plus a libinput touchpad pressure override matched to the B9406 DMI. |
| `ojuny-asus-rog-z13-gz302` | udev rule that marks the 0b05:1a30 touchpad as an internal touchpad. |
| `ojuny-asus-zenbook-ux5406aa` | Kernel parameter `xe.enable_dpcd_backlight=1`. |
| `ojuny-lenovo-yoga-pro-7-14iah10` | Modprobe option `snd-sof-intel-hda-generic hda_model=alc287-yoga9-bass-spk-pin`. |

These modules are imported only through the profile mechanism. Quirks are not
applied by DMI predicates independent of the profile table, and a model that
matches no row gets no quirk import.

## Kernel selection with facter

The System page has an `ojuny.kernel` dropdown. Its constants are `lts`
(default), `latest`, `zen`, `cachyos-latest`, `cachyos-lts`, `facter` and
`Derived Minimal (Experimental)`. The console template exposes the same
dropdown.

When `ojuny.kernel = "facter"`, the backend sets `boot.kernelPackages` with
`lib.mkDefault pkgs.linuxPackages`. A detected `nixos-hardware` profile that
sets its own kernel package therefore wins, and a profile that sets none leaves
the default LTS kernel in place. The other explicit choices use
`lib.mkOverride 99`, which sits above a plain profile assignment and below a
host `lib.mkForce`.

`Derived Minimal (Experimental)` builds a local kernel from `pkgs.linux_7_3`
with a generated configuration. It reads the facter report for detected
drivers and device classes, includes declared filesystems and enabled system
features, and adds the static switches for Wi-Fi, USB networking, webcam,
gamepad, Bluetooth, printing, LUKS, network filesystems, legacy hardware, and
debug and tracing support. The kernel is built locally, is not cached, and can
omit hardware support.

The minimal, home server, modular server and CI server templates do not expose
this kernel selector and do not read the report for kernel selection.

## Template differences

- Mainline desktop: full profile table, facter page and widget, GPU variant
  resolution, device quirks, kernel selector and generated hardware under
  `modules/07-system/`.
- Console: the same profile, facter, GPU and kernel stack under
  `modules/05-system/`, plus gamescope display and upscaling settings, controller
  support and the optional EACv2 boot mode.
- Minimal: hardware and bootloader generation and a facter report, with no
  profile table, hardware settings page or GPU resolution.
- Home server and modular server: generated hardware, bootloader, facter report
  and an empty quirks module, with no profile table or hardware page.
- CI server: generated hardware and bootloader with its own simpler
  `regenerate-hardware` script, storage mounts, sizing guidance and an aarch64
  builder guest.
- Pro, Obunny, Fleet, Cluster and Pentest server: draft or unbuilt. Their
  pages are short stubs.

## Limits

The coverage table is a test set, not a certification program, and no row is
currently marked `tested`. The generator writes a profile import but does not
prove that the profile builds or boots on the machine. Matching depends on
SMBIOS strings; an unusual manufacturer or product string can fall through to
`unmatched`. The GPU ownership table is partial, and a managed profile hides
manual graphics controls even when you want an override. `regenerate-hardware`
needs root for a full run and needs `nixos-facter`; `--profile-only` rewrites
only the quirks module and leaves the hardware module and facter report as they
are. The facter report must be tracked in Git, or a Git flake will not expose
it. No hardware test run is recorded for the profile selection or GPU variant
paths in these repositories.

## Sources

- [Hardware coverage](https://github.com/ojuny-project/ojuny-template/blob/main/docs/hardware-coverage.md)
- [Hardware matrix](https://github.com/ojuny-project/ojuny-template/blob/main/docs/hardware-matrix.md)
- [Host setup and hardware profiles](https://github.com/ojuny-project/ojuny-template/blob/main/docs/03-host-setup.md)
- [Hardware profile module](https://github.com/ojuny-project/ojuny-template/blob/main/modules/backend/01-system/10-hardware-profile.nix)
- [Facter backend](https://github.com/ojuny-project/ojuny-template/blob/main/modules/backend/01-system/09-facter-backend.nix)
- [Hardware profile page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/07-system/09-facter.nix)
- [Device quirks](https://github.com/ojuny-project/ojuny-template/blob/main/modules/backend/01-system/device-quirks.nix)
- [regenerate-hardware script](https://github.com/ojuny-project/ojuny-template/blob/main/scripts/regenerate-hardware.py)
- [generate-hw script](https://github.com/ojuny-project/ojuny-template/blob/main/scripts/generate-hw.sh)
- [Derived kernel backend](https://github.com/ojuny-project/ojuny-template/blob/main/modules/backend/01-system/12-derived-kernel.nix)
