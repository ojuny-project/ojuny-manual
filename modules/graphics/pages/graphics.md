# Graphics

> Status: implemented in the template modules and CLI; the hardware matrix is a support contract, not a test report. No live GPU session is recorded for this manual page.

## What this covers

The Graphics page: automatic GPU vendor detection, manual targets, `nixos-hardware` profile ownership, Intel and AMD legacy paths, NVIDIA driver branches, hybrid PRIME and Mesa offload, compute accelerators, graphics acceleration, firmware and microcode, and the Performance switches. It also covers the Console Gamescope display and upscaling pages and the `ojuny display` runtime commands.

## Graphics page and target selection

The desktop template page is `modules/07-system/04-graphics.nix`, in category `07-System` with order 40, backed by `modules/backend/01-system/04-graphics-backend.nix`. The Console template has the same driver, hybrid, compute, and acceleration controls at `modules/05-system/05-graphics.nix`.

**GPU vendor** (`ojuny.gpu`) defaults to `auto` and offers:

`auto`, `intel`, `amd`, `nvidia`, `hybrid-intel-nvidia`, `hybrid-amd-nvidia`, `hybrid-intel-amd`, `generic`, and `none`.

- `auto` reads `hardware.graphics_card` from the `nixos-facter` report. A machine without a classifiable PCI display controller resolves to `unknown` and then to `none`.
- `generic` uses Mesa and modesetting on unknown hardware without facter detection or software rendering.
- `none` is for a VM or a machine with no usable GPU. It enables software rendering, allows the wlroots software renderer, and sets the Dux Qt runtime to OpenGL software rendering on the GUI thread.
- The concrete vendor and hybrid targets are manual overrides when no hardware profile owns the GPU settings.

Intel GPUs with a pre-Broadwell PCI device ID select the legacy i965 path and software GL automatically. The **Legacy Intel configuration** switch forces that path on other models. The AMD side offers **Legacy AMD configuration** (radeon and r600 VA-API for pre-GCN), **GCN 1.0 and 2.0 support** (amdgpu on SI and CIK with the matching radeon support disabled), and **AMDGPU in initrd** (on by default).

## Profile ownership

When a selected `nixos-hardware` profile ships GPU settings, the profile owns the drivers, PRIME bus IDs, and VA-API packages. The profile page marks the GPU settings as managed, and the manual driver, PRIME, and bus ID controls do not take effect. The template emits its non-managed graphics settings at default priority, so a profile definition wins even when `gpuProfiles` has no entry for the model.

The effective target, bus IDs, and NVIDIA branch come from the profile when `auto` is selected. A manual concrete target still wins only when the profile does not own the GPU settings. The Hardware report page shows the detected model, profile, coverage state, effective GPU layout, source, and whether the profile manages the GPU.

## NVIDIA branches

The **NVIDIA driver branch** dropdown (`ojuny.gpuNvidia.branch`) appears for `nvidia`, `hybrid-intel-nvidia`, and `hybrid-amd-nvidia`:

| Choice | Driver or behavior |
| --- | --- |
| `auto` | Uses the detected profile branch; selects a legacy branch for Fermi and Kepler cards from the PCI device ID. |
| `production` | Stable 595 driver. |
| `latest` | 615 driver; may break on new hardware. |
| `legacy_580` | Maxwell, Pascal, and Volta, including GTX 750 Ti; native Wayland and recommended for those cards. |
| `legacy_470` | Kepler. |
| `legacy_390` | Fermi. |
| `nouveau` | Mesa and NVK. |

When a proprietary branch is selected, the backend sets the NVIDIA package, disables `nvidiaSettings`, enables modesetting, and for `production` or `latest` allows the **NVIDIA open kernel modules** switch (`ojuny.gpuNvidia.open`) for Turing and newer. The open-module switch is ignored for legacy branches and Nouveau. Other NVIDIA drivers are not offered by the page.

## Hybrid graphics and offload

The Hybrid group sets the bus IDs for Intel, AMD, NVIDIA, and the discrete GPU. Defaults are `PCI:0:2:0` for Intel, `PCI:5:0:0` for AMD and discrete, and `PCI:1:0:0` for NVIDIA.

- **Offload command** (`ojuny.gpuOffload.enable`, on by default) installs `ojuny-offload` for hybrid selections. On proprietary NVIDIA hybrids, the backend enables NVIDIA PRIME render offload and passes the Intel or AMD and NVIDIA bus IDs. On hybrid Intel plus AMD, it uses Mesa offload.
- **Mesa offload command** (`ojuny.gpuMesaOffload.enable`, off by default) installs `ojuny-offload` for `intel`, `amd`, `intel+intel`, and `amd+amd` systems with DRI_PRIME and Vulkan device selection.

Usage:

```sh
ojuny-offload application [arguments]
```

For proprietary NVIDIA hybrids, the wrapper exports `__NV_PRIME_RENDER_OFFLOAD=1`, `__GLX_VENDOR_LIBRARY_NAME=nvidia`, `__VK_LAYER_NV_optimus=NVIDIA_only`, and `__NV_PRIME_RENDER_OFFLOAD_PROVIDER=NVIDIA-G0`. For Mesa offload it reads the GPU vendor and device IDs from sysfs and exports `DRI_PRIME=pci-<bus>` and `MESA_VK_DEVICE_SELECT=<vendor>:<device>!`. Nouveau hybrids use the Mesa offload variables even when the NVIDIA branch is Nouveau.

## Compute accelerators

**Compute accelerator** (`ojuny.gpuCompute`) defaults to `none` and offers `amd-instinct`, `nvidia-datacenter`, and `intel-datacenter`. The selector never changes the display GPU driver.

- `amd-instinct` installs ROCm libraries and tools (`clr`, `rocblas`, `hipblas`, `rocminfo`, `rocm-smi`) and creates the `render` and `video` groups. Add the user on the Users page.
- `nvidia-datacenter` installs the CUDA toolkit and cuDNN. It requires a display GPU that is not using an NVIDIA display driver; selecting it with an NVIDIA display target fails an assertion.
- `intel-datacenter` installs Intel compute-runtime, Level Zero, oneAPI Toolkit, and clinfo.

Datacenter GPUs are compute targets, not display targets.

## Acceleration, firmware, and microcode

- **Graphics acceleration** (`hardware.graphics.enable`) is on.
- **32-bit graphics** (`ojuny.gpu32Bit`) is off by default and installs 32-bit graphics libraries for 32-bit games and Wine; a hardware profile that owns the GPU settings supplies its own value.
- **Redistributable firmware** (`hardware.enableRedistributableFirmware`) is on for Wi-Fi, GPU, and other firmware blobs.
- Intel and AMD microcode updates are enabled on x86.
- Intel VA-API uses iHD plus media and compute packages on current hardware, or i965 on the legacy path; `LIBVA_DRIVER_NAME` is set to `iHD` or `i965`.
- AMD sets `LIBVA_DRIVER_NAME` to `radeonsi` or `r600`, enables amdgpu in initrd where configured, and writes SI/CIK module parameters when GCN 1.0 and 2.0 support is on.

## Performance switches

The desktop Graphics page has two independent switches in the Performance group:

| Switch | Option | Apply command | Effect |
| --- | --- | --- | --- |
| Disable Visual Effects | `ojuny.disableVisualEffects` | `ojuny-display-tweaks effects %%val%%` | Forces off mango and DMS blur, shadows, transparency, and elevation. Border rounding and gaps stay. |
| Disable Animations | `ojuny.disableAnimations` | `ojuny-display-tweaks animations %%val%%` | Forces off mango animations and DMS animation durations. |

Both default to off and override the individual effect or animation switches. With Apply changes immediately on, the apply command reaches the running session; the Nix value persists only after Save and rebuild. Neither switch changes a driver or GPU target.

## Console display and upscaling

The Console template has separate Display and Upscaling pages for the Gamescope session. Display options include HDR (`--hdr-enabled`), VRR (`--adaptive-sync`), inverse tone mapping (`--hdr-itm-enabled`), SDR gamut wideness (default `1.0`), SDR content nits (default `400`), ITM SDR and target nits (defaults `100` and `1000`), output width, height, and refresh (default `0`, meaning the display mode), framerate limit (default `0`, disabled), force windows fullscreen (default true), immediate flips, force composition, and force orientation (default `normal`).

The Upscaling page writes the Gamescope scaler, filter, and sharpness:

- **Scaler** (`desktop.ojuny.console.display.scaler`) choices are `auto`, `integer`, `fit`, `fill`, `stretch`; `auto` keeps the Gamescope default and the rest pass `-S`.
- **Filter** (`filter`) choices are `linear`, `nearest`, `fsr`, `nis`, `pixel`, `sgsr`; `linear` keeps the default and the rest pass `-F`. `fsr` selects AMD FidelityFX Super Resolution 1.0, `nis` selects NVIDIA Image Scaling, and `sgsr` selects Snapdragon Game Super Resolution.
- **Sharpness** (`sharpness`) is a slider from 0 to 20, default 2, passed as `--sharpness`; 0 is maximum sharpness, 20 is minimum, and it is used by FSR, NIS, and SGSR.

The Console template's settings surface is `nix-web-gui`; there is no separate desktop-style console settings frontend in `ojuny-console-desktop`.

## Runtime display commands

`ojuny display` wraps Dux Modular Shell's display and brightness helpers:

```sh
ojuny display list
ojuny display current
ojuny display brightness get
ojuny display brightness set 60
ojuny display brightness up
ojuny display brightness down
```

`list` and `current` print outputs from `dms randr`. Brightness uses the first backlight device reported by `dms brightness list`; `up` and `down` change it by 5 and clamp to 0 to 100. These commands need a running Mango and Dux Modular Shell session and change only the running session. Persistent display, monitor, and GPU settings belong in the flake and require:

```sh
sudo ojuny rebuild
```

## Supported hardware contract

The hardware matrix is the support contract for the Graphics page, not a test report:

- **Intel:** Broadwell through Core Ultra Series 2 use the Intel path; Haswell and older need Legacy Intel configuration; pre-Haswell is display only. Xeon and Pentium lines follow the iGPU or discrete GPU rule in the matrix.
- **AMD:** GCN 3.0 and newer, Ryzen Vega and RDNA use `amd`; GCN 1.0 and 2.0 use `amd` with GCN support; pre-GCN uses the legacy path. AMD FX and Phenom are CPU only with a supported discrete GPU.
- **NVIDIA:** consumer and professional cards use the selected branch. Turing and newer support production or latest. Maxwell, Pascal, and Volta use legacy 580. Kepler and newer can use Nouveau; Fermi and older have Nouveau OpenGL only.
- **Software rendering:** `none` is for a VM or no usable GPU; it is not a gaming path.

## Limits

- NVIDIA 470 and 390 lack GBM and cannot run Mango. Use Nouveau or a separate X11 session for those cards.
- Nouveau covers Kepler and newer. Maxwell, Pascal, and Volta have limited reclocking, with Maxwell 1 as the best case; Kepler uses Vulkan 1.2. Fermi and older have OpenGL only and no usable Vulkan for modern Proton.
- Datacenter GPUs are compute targets only. `nvidia-datacenter` cannot share the display with an NVIDIA display driver.
- Software rendering needs a KMS-capable display driver. A software-rendered Mango compositor cannot composite a GPU-accelerated Xwayland game window.
- A hardware profile that owns the GPU settings overrides the manual Graphics controls. The hardware matrix is a support contract, not a record that each row was tested on Ojuny.
- Console HDR, VRR, scaling, tone mapping, sharpness, and orientation only pass Gamescope flags; they cannot make unsupported GPU, kernel, Mesa, or display combinations work. Console display options and the session are not hardware-tested.
- Runtime brightness, effects, and animation changes are not configuration and may be discarded by a reload or rebuild.
- No GPU vendor path, hotplug event, or gaming session is recorded as tested for this manual page.

## Sources

- [Template Graphics page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/07-system/04-graphics.nix)
- [Template graphics backend](https://github.com/ojuny-project/ojuny-template/blob/main/modules/backend/01-system/04-graphics-backend.nix)
- [Hardware matrix](https://github.com/ojuny-project/ojuny-template/blob/main/docs/hardware-matrix.md)
- [Template hardware coverage](https://github.com/ojuny-project/ojuny-template/blob/main/docs/hardware-coverage.md)
- [Console Graphics page](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/05-system/05-graphics.nix)
- [Console Display page](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/02-core/01-display.nix)
- [Console Upscaling page](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/02-core/10-upscaling.nix)
- [Console desktop options](https://github.com/ojuny-project/ojuny-console-desktop/blob/main/docs/options.md)
- [Console template console journey](https://github.com/ojuny-project/ojuny-console-template/blob/main/docs/console.md)
- [ojuny CLI reference](https://github.com/ojuny-project/ojuny-cli/blob/main/docs/cli-reference.md)
- [ojuny display handler](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-cli/lib/subtrees/display.sh)
