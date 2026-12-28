# Hardware coverage and matrix

> Status: the coverage table is generated from the profile module and checked against the generator script. No row is marked tested; the matrix is a support contract, not a test report.

## What this covers

The model coverage table, its states and GPU ownership rules, the reference x86
parity notes, and the supported graphics matrix for CPU generation, display
targets, hybrid GPUs and compute accelerators.

## Coverage table

The shared table is `hardwareProfiles` in
`modules/backend/01-system/10-hardware-profile.nix` (console:
`modules/backend/05-system/10-hardware-profile.nix`). The same data is mirrored
in `scripts/regenerate-hardware.py`. The hardware profile test fails when the
two tables, the GPU variant table, the vendor alias list or the rendered
coverage tables differ.

The table currently has 145 rows across 25 vendors. The check reports 152
supported profile slugs, the additional slugs being GPU variant profiles that
are selected for specific layouts. States are:

| State | Meaning |
| --- | --- |
| `tested` | The profile was built and booted on that model. |
| `untested` | The profile is offered in the dropdown but has not been verified in the repository. It is an upstream `nixos-hardware` profile or an Ojuny quirk profile. |
| `unsupported` | A profile exists, but the template does not select it automatically or offer it in the dropdown. |
| `unmatched` | No row matched the detected machine. |

The code has no separate `unverified` value; a profile that has not been
verified is marked `untested`. No row is currently `tested`: 143 rows are
`untested` and 2 are `unsupported`, the Samsung NP900X3C and Toshiba Satellite.
The maintainer test hardware is the Microsoft Surface Go and the Lenovo
ThinkPad X1 Carbon, but no build was recorded for this pass.

Matching uses the lowercased `smbios.system.product` or
`smbios.system.version`, gated by a vendor alias derived from
`smbios.system.manufacturer`. Vendors with rows include:

- Apple MacBook Pro, MacBook Air 7/8/9 and Mac mini.
- ASUS ROG Strix, ROG Zephyrus, ROG Flow, ROG Ally, ProArt PX13, Pro WS X570,
  ExpertBook B9406, Zenbook UX371/UX535/UX5406AA and several ROG laptops.
- Chuwi MiniBook X.
- Dell XPS 13, XPS 15, XPS 17, Latitude, Precision, including NVIDIA and Intel
  variants of several XPS rows.
- Framework Laptop 12, 13 and 16, and Framework Desktop.
- Gigabyte B550 and B650.
- Google Pixelbook, Brya and Rex.
- GPD Pocket, Win, Win Max 2 and Win Mini.
- HP EliteBook, ProBook, 14s, 15s and Omen.
- Huawei Machc, Intel NUC and Lenovo ThinkPad X1 Carbon, T14, T14s, X13, Yoga,
  IdeaPad and Legion.
- Microsoft Surface Go, Surface Pro 3, Pro 9, Surface Pro Intel and Surface
  Laptop AMD.
- MSI GF63, GS60, GL62, GL65, Prestige 15 and B550 Tomahawk.
- Panasonic Let's Note CF-LX3 and CF-LX4, Purism Librem 13 and 15, Razer Blade
  14, Slimbook Hero, StarLabs StarLite, System76 Gaze/Galago/Darter/Thelio with
  a catch-all System76 row, Tuxedo models and Xiaomi RedmiBook 15 and 16.

The Ojuny-owned `ojuny-` profiles are `ojuny-asus-expertbook-b9406`,
`ojuny-asus-zenbook-ux5406aa`, `ojuny-asus-rog-z13-gz302` and
`ojuny-lenovo-yoga-pro-7-14iah10`. They import local modules through
`self.modules.nixos.<slug>` instead of the `nixos-hardware` input.

### Reference x86 parity

The mainline coverage document compares the reference Arch installer's DMI
predicates with Ojuny profiles. The summary at this commit is:

- ASUS ROG family, ProArt PX13 HN7306EAC, ExpertBook B9406, Zenbook UX5406AA and
  ROG Flow Z13 GZ302 have rows.
- ASUS ProArt P14 H7407BA, Lenovo Yoga Slim 7x and ThinkPad T14s Gen 6 are out
  of scope because they are aarch64.
- Dell XPS 13 DX13260 and XPS 14/16 2026 are blocked: there is no
  `nixos-hardware` profile, and the sidecar amplifier, Cirrus firmware, haptic
  touchpad and speaker tuning packages are not in nixpkgs.
- Framework 16 and Framework 13 AMD audio have rows. Lenovo Yoga Pro 7 14IAH10
  has an Ojuny profile.
- Microsoft Surface is covered by the Surface Go, Pro 3, Pro 9, Pro Intel and
  Laptop AMD rows. Intel Macs and T2 are only partially covered; `apple-t2` is
  not selected.
- Generic Intel laptops are blocked because thermald, lpmd, SOF, IPU7, Wi-Fi 7
  EHT and FRED are not applied outside a model profile.

### GPU ownership

`gpuProfiles` in the same module has 42 entries. A profile entry with `owns =
true` imports its own video drivers, PRIME bus IDs and VA-API packages. The
Graphics backend then stops emitting those definitions so the upstream module
owns them without a priority conflict.

A profile can split into GPU variants. Each variant names a layout and
optionally a replacement profile slug. Automatic selection uses the variant
whose layout matches the detected layout, falling back to the first variant.
For example:

- `asus-ally-rc71l` uses the `amd` layout.
- `asus-flow-gv302x-amdgpu` uses `asus-flow-gv302x-nvidia` when the detected
  layout is `hybrid-amd-nvidia`.
- Several Dell XPS 15 profiles have an Intel base and an NVIDIA variant, or the
  reverse.
- `framework-16-amd-ai-300-series` uses
  `framework-16-amd-ai-300-series-nvidia` for a hybrid layout.
- `lenovo-yoga-7-14ARH7-amdgpu` uses `lenovo-yoga-7-14ARH7-nvidia` for a
  hybrid layout.

The Graphics page target `auto` reads `hardware.graphics_card` from the facter
report. The key is optional. A machine without a classifiable PCI display
controller resolves to `unknown`, then to `none` on the Graphics page. When a
profile owns the GPU settings, the profile page marks them managed. The
template still emits non-managed graphics settings at default priority, so a
profile definition wins even when the model is absent from `gpuProfiles`; the
table selects the layout and managed state, not package ownership correctness.
The concrete targets remain manual overrides.

Intel GPUs with a pre-Broadwell PCI device ID select i965 VA-API and software GL
automatically, with or without a matching profile.

## Supported hardware matrix

The matrix describes configurations the Graphics page can set up and the
combinations outside the supported desktop paths. It is not a test report.

### Automatic selection and performance

The Graphics page defaults to `auto`. When a selected `nixos-hardware` profile
owns the GPU, the template's manual driver, PRIME and bus ID controls do not
take effect. Intel and AMD microcode updates are both enabled.

The Performance group has two independent switches:

- **Disable Visual Effects** forces off mango and DMS blur, shadows,
  transparency and elevation.
- **Disable Animations** forces off mango animations and DMS animation
  durations.

Border rounding and gaps stay unchanged.

### CPU support

CPU support follows the kernel and the selected graphics path. These ranges are
the support contract, not a test report.

| Vendor | Line | Supported generations | Integrated graphics | Notes |
| --- | --- | --- | --- | --- |
| Intel | Core | Broadwell (5th gen) through Core Ultra Series 2 | Intel HD, UHD, Iris, Iris Xe or Arc | Haswell and older need Legacy Intel configuration. Pre-Haswell is display only. Newer Core Ultra generations follow kernel support. |
| Intel | Pentium, Celeron, Atom | Broadwell and newer | Intel HD or UHD | Older generations are display only. |
| Intel | Xeon E3, E5, E7 | Haswell (E3 v3, E5 v3) and newer, including Broadwell-EP and Skylake | Some E3 parts have Intel HD or P graphics; E5 and E7 do not | Use the Intel integrated path only when the part has an iGPU. |
| Intel | Xeon W | W-1200 and W-1300; W-2400 and W-3400 | UHD on W-1200 and W-1300; none on W-2400 and W-3400 | Workstation line. |
| Intel | Xeon Scalable | Skylake-SP through Granite Rapids and Sierra Forest | None | Requires a supported discrete display GPU. |
| AMD | Ryzen | Zen (1000) through Zen5 (9000 and Ryzen AI 300) | Vega on 2000G and 3000G, RDNA2 on 6000, RDNA3 on 7000 and 8000 | Supported through the AMD or Intel plus AMD path. |
| AMD | Athlon | Zen-based 200GE and 3000G | Vega | Supported. |
| AMD | Threadripper | Zen (1000) through Zen4 and Zen5 (7000 and 9000) | None | Requires a supported discrete display GPU. |
| AMD | EPYC | Naples (7001) through Turin (9005) | None | Requires a supported discrete display GPU. |
| AMD | FX and Phenom | Legacy generations | None | CPU only with a supported discrete GPU. No integrated graphics path. |

### Display targets

| Target | Hardware | GUI selection | Notes |
| --- | --- | --- | --- |
| Intel integrated | Broadwell and newer | `intel` | iHD VA-API and Xe or Arc media packages. |
| Intel integrated, legacy | Haswell and older | `intel` with Legacy Intel configuration | i965 VA-API. Display works through modesetting. i965 lacks OpenGL 3.3, so the session uses software GL. |
| Intel discrete | Arc Alchemist and Battlemage, Arc Pro | `intel` | Modesetting plus the Intel media stack. |
| AMD integrated | GCN 3.0 and newer, Ryzen Vega and RDNA | `amd` | amdgpu and radeonsi. |
| AMD integrated, GCN 1.0 and 2.0 | SI and CIK APUs | `amd` with GCN 1.0 and 2.0 support | amdgpu with the SI and CIK module parameters. |
| AMD integrated, pre-GCN | TeraScale APUs | `amd` with Legacy AMD configuration | radeon and r600 VA-API. |
| AMD discrete | Radeon RX 400 and newer, Radeon Pro | `amd` | amdgpu and radeonsi. ROCm is not installed by the display target. |
| NVIDIA consumer and professional | GeForce, Quadro and RTX Pro | `nvidia` | Driver branch selected separately. |
| NVIDIA production | Turing and newer | `nvidia`, branch `production` | 595 driver. |
| NVIDIA latest | Turing and newer | `nvidia`, branch `latest` | 615 driver. It may break on new hardware. |
| NVIDIA legacy 580 | Maxwell, Pascal and Volta, including GTX 750 Ti | `nvidia`, branch `legacy_580` | Native Wayland. Recommended for these cards. |
| NVIDIA Nouveau | Kepler and newer | `nvidia`, branch `nouveau` | Mesa and NVK. See the limits below. |
| Software rendering | No usable GPU, VM | `none` | Desktop only, not a gaming path. Selects the Pixman Mango compositor renderer, Dux Qt OpenGL software rendering on the GUI thread, Mesa software GL, the Cairo GTK renderer and the lavapipe Vulkan driver. |

### Hybrid targets

| Target | Display GPU | Render GPU | GUI selection | Notes |
| --- | --- | --- | --- | --- |
| Intel plus NVIDIA | Intel | NVIDIA | `hybrid-intel-nvidia` | PRIME render offload for proprietary branches; Mesa offload for Nouveau. |
| AMD plus NVIDIA | AMD | NVIDIA | `hybrid-amd-nvidia` | PRIME render offload for proprietary branches; Mesa offload for Nouveau. |
| Intel plus AMD | Intel | AMD | `hybrid-intel-amd` | Mesa offload with `DRI_PRIME` and `MESA_VK_DEVICE_SELECT`. |
| AMD plus AMD | AMD integrated | AMD discrete | `amd` with Mesa offload command | Mesa offload. No separate hybrid target. |
| Intel plus Intel | Intel integrated | Intel discrete | `intel` with Mesa offload command | Mesa offload. No separate hybrid target. |

`ojuny-offload` is available only for hybrid selections and for the Intel and
AMD Mesa offload switches.

### Non-consumer hardware and compute

Xeon, Ryzen, Athlon, Threadripper and EPYC CPUs use the kernel with a supported
integrated or discrete display GPU. Arc Pro is a display target through
`intel`; Radeon Pro is a display and media target through `amd`. Intel Data
Center GPU Flex and Max are compute-only and not display targets. AMD Instinct
is compute-only through ROCm, and NVIDIA Tesla and data center cards are
compute-only.

The compute accelerator selector has three choices and never changes the
display GPU driver:

| Selector | Stack | Notes |
| --- | --- | --- |
| AMD Instinct | ROCm, rocBLAS, hipBLAS, rocminfo and rocm-smi | Requires a display GPU for the desktop. Creates the `render` and `video` groups; add the user to them on the Users page. |
| NVIDIA data center | `nvidia_dc` and CUDA | Requires a display GPU that is not using an NVIDIA display driver. |
| Intel data center | Intel compute-runtime, Level Zero, oneAPI Toolkit and clinfo | Compute only. |

## Explicit limits

- NVIDIA 470 and 390 lack GBM and cannot run Mango. Use Nouveau or a separate
  X11 session for those cards.
- Nouveau covers Kepler and newer. Maxwell, Pascal and Volta have limited
  reclocking; Maxwell 1, including the 750 Ti, is the best case. Kepler uses
  Vulkan 1.2.
- Fermi and older have Nouveau OpenGL only and no usable Vulkan for modern
  Proton.
- Datacenter GPUs are compute targets and are not display targets.
- Software rendering needs a KMS-capable display driver and is not a gaming
  path.
- A software-rendered Mango compositor cannot composite a GPU-accelerated
  Xwayland game window.
- The coverage table and matrix are not certification or test reports. No
  hardware run is recorded for the rows or graphics combinations in this
  repository.

## Sources

- [Hardware coverage document](https://github.com/ojuny-project/ojuny-template/blob/main/docs/hardware-coverage.md)
- [Hardware matrix document](https://github.com/ojuny-project/ojuny-template/blob/main/docs/hardware-matrix.md)
- [Hardware profile table](https://github.com/ojuny-project/ojuny-template/blob/main/modules/backend/01-system/10-hardware-profile.nix)
- [Hardware profile check](https://github.com/ojuny-project/ojuny-template/blob/main/tests/check-hardware-profile.py)
- [Console hardware profile table](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/backend/05-system/10-hardware-profile.nix)
