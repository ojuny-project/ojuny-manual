# System configuration

> Status: implemented in the template source. The settings page and backend options exist and are covered by template checks; no per-option live run is recorded.

## What this covers

The core NixOS configuration shared across Ojuny installs: hostname, time zone and locale, console keymap, kernel selection including the experimental derived kernel, zswap and transparent huge pages, the patches switch, package sources, the systemd-boot generation limit, state version, and the flake path projection. It does not cover desktop display layout, networking, or per-user accounts.

## Where the settings live

The settings menu page is `modules/07-system/01-configuration.nix`, with the `System` menu in category `07-System`, order 10. It declares `flake.modules.nixos.system-configuration` and `flake.modules.nixos.system-bootloader-limits`. The matching backend is `modules/backend/01-system/01-configuration-backend.nix`, which declares `system-configuration-backend` and the `ojuny.*` options. The derived kernel backend is `modules/backend/01-system/12-derived-kernel.nix`.

The system host imports the configuration module. The options can also be set by hand in the flake, and the settings menu writes the same options.

## Identity, time, locale, and keymap

- **Hostname.** `networking.hostName` defaults to `ojuny` on the settings page. The setup script asks for a hostname and uses `ojuny` when the answer is empty.
- **Time zone.** `time.timeZone` defaults to `Europe/Amsterdam` with a dropdown of common zones. Changing it on the settings page runs `timedatectl set-timezone` as an apply command. The **Automatic time zone** switch (`ojuny.time.auto`, default off) enables `services.automatic-timezoned` and `services.geoclue2` to set the zone from location. The manual time zone control is hidden while automatic time zone is on.
- **Locale.** `i18n.defaultLocale` defaults to `en_US.UTF-8` with a dropdown of common locales, and applies with `localectl set-locale LANG=<value>`. Dux Modular Shell follows the system locale by default, while its own Locale settings can override it at runtime. `ojuny.i18n.extraLocaleSettings` is an attribute set of `locale` entries for category overrides such as `LC_TIME`; the backend maps it into `i18n.extraLocaleSettings`.
- **Console keymap.** `console.keyMap` defaults to `us` and applies with `localectl set-keymap`. It is used on the TTY; the Wayland layout is configured on the Display page.

## Kernel selection

`ojuny.kernel` selects the Linux kernel package set. The default is `lts`.

| Choice | Effect |
| --- | --- |
| `lts` | The nixpkgs default LTS kernel (`pkgs.linuxPackages`). |
| `latest` | The nixpkgs latest kernel (`pkgs.linuxPackages_latest`). |
| `zen` | The nixpkgs Zen kernel (`pkgs.linuxPackages_zen`). |
| `cachyos-latest` | CachyOS latest from the `nix-cachyos-kernel` input. |
| `cachyos-lts` | CachyOS LTS with LTO from the same input. |
| `facter` | The kernel supplied by the detected nixos-hardware profile, falling back to LTS when the profile supplies none. |
| `Derived Minimal (Experimental)` | A locally built kernel from a pinned 7.3 base using detected hardware and enabled features. |

The backend assigns `boot.kernelPackages` at override priority 99 for every choice except `facter`, so a host-level `lib.mkForce` assignment still wins. The `facter` choice uses `lib.mkDefault pkgs.linuxPackages`, which lets a hardware profile assign its own kernel above that default.

Both CachyOS choices add the `nix-cachyos-kernel` overlay and configure the CachyOS cache (`https://cache.lantian.pub/lantian`) with its signing key.

### Derived Minimal options

The **Derived Minimal (Experimental)** kernel builds entirely on the local machine. It is not cached, and it can omit hardware support that is neither detected nor enabled. Its group exposes static switches under `ojuny.derivedKernel.*`:

| Switch | Adds support for |
| --- | --- |
| `wifi` | Wi-Fi stack and drivers, including a USB Wi-Fi dongle. |
| `usbNetworking` | USB tethering and USB Ethernet. |
| `webcam` | USB and media camera drivers. |
| `gamepad` | Gamepad drivers; Steam and the xpadneo option already include these. |
| `bluetooth` | Bluetooth stack, including a USB adapter. |
| `printing` | USB and parallel printer drivers. |
| `luks` | dm-crypt and common cipher modules, including encrypted data volumes not opened before root. |
| `networkFilesystems` | NFS, CIFS, and 9P client support. Declared file systems include their own filesystem module. |
| `legacyHardware` | FireWire, PCMCIA, ISDN, DSL, ham radio, DVB, TV, floppy, tape, Zip, chip card, and braille support. |
| `debugTracing` | Kernel debug information, ftrace, and kprobes. Off by default; hardening stays enabled. |

A switch forces its component in. Detected hardware and declared features include their components automatically.

## zswap and memory tuning

The same settings page tunes swap compression:

- `boot.zswap.enable` defaults to `false`.
- When zswap is enabled, the compressor defaults to `zstd`, the shrinker is enabled, the accept threshold is 90 percent, and the pool size (`boot.zswap.maxPoolPercent`) defaults to 25 percent of RAM.
- Transparent huge pages default to `madvise` through `boot.kernel.sysfs.kernel.mm.transparent_hugepage.enabled`.

## Patches switch

`ojuny.patches` (default `false`) turns on automatic import of `patch-` modules placed in the repository. The settings page labels it **Enable patches**. Installed patch modules are imported by the patches module while this switch is on.

## Package sources

The **Binaries** group selects how release tools are built or downloaded. `ojuny.binaries.mode` has three choices:

- `source` builds the tool from the flake inputs. It is the default.
- `latest` installs the newest release recorded in the repository's `binary-url.json`.
- `tag` installs a named release from the same file.

`ojuny.binaries.tag` is an advanced fallback tag used in tag mode when a tool has no tag of its own. Each tool can override the shared mode with an advanced dropdown whose choices are `auto`, `source`, `latest`, and `tag`; `auto` follows `ojuny.binaries.mode`. Per-tool tag fields override the fallback tag. Tag mode fails evaluation when no tag is set or when the tag is not recorded in `binary-url.json`.

| Tool group | Option prefix | Default override |
| --- | --- | --- |
| Command line (`ojuny` and `ojuny-patches`) | `ojuny.binaries.cli` | `auto` |
| Nix cleaner | `ojuny.binaries.cleaner` | `auto` |
| Cache discovery | `ojuny.binaries.cacheDiscovery` | `auto` |
| Builder discovery | `ojuny.binaries.builderDiscovery` | `source` |
| Registry editor | `ojuny.binaries.regedit` | `auto` |
| Settings GUI | `ojuny.binaries.settingsGui` | `auto` |
| Welcome | `ojuny.binaries.welcome` | `auto` |
| Shell GUI | `ojuny.binaries.shellGui` | `auto` |
| Update GUI and daemon | `ojuny.binaries.simpleUpdateGui` | `auto` |

Each has a matching `<name>Tag` option. Builder discovery stays on `source` until its first release.

The offline manual has a separate selector, `ojuny.manual.source`, with `source`, `latest`, and `tag`; it defaults to `source` because the manual tracks the rolling repository. `ojuny.manual.tag` supplies the release tag in tag mode. The backend installs the manual package under the selected source.

## Boot generation limit and state version

`flake.modules.nixos.system-bootloader-limits` sets `boot.loader.systemd-boot.configurationLimit = 50`. The host imports module includes it, and the settings page exposes it as **Boot generations** with a spin control. A higher limit keeps more systemd-boot generations, which means more kernels and initrds retained in the boot partition.

`system.stateVersion = "26.11"` is set in the configuration module with no `@option` annotation, so the settings menu never shows it. It describes the initial state of the installation. Do not change it to match a later release. The user module owns `home.stateVersion` separately.

The backend also sets the distribution identity (`system.nixos.distroName = "Ojuny"`, `system.nixos.distroId = "ojuny"`) and projects the flake location. See [Flake module contract](flake-contract.md) for `ojuny.repoPath`, `/etc/ojuny/flake-path`, and the `OJUNY_REPO_PATH`, `OJUNY_FLAKE`, and `/etc/ojuny/flake-source` projections.

## Limits

- Automated checks cover the option wiring and resource calculations. No page-level live run records changing each setting on a running desktop.
- The derived kernel is experimental, builds locally, is not cached, and only provides drivers for detected hardware plus the enabled switches. Enabling extra support increases build time.
- `facter` kernel selection depends on the detected nixos-hardware profile. Without a profile kernel, it falls back to LTS.
- The systemd-boot generation limit only governs systemd-boot; it does not limit GRUB entries or generations stored elsewhere.
- Tag-mode package sources require a release recorded in `binary-url.json`. Source mode requires the build inputs and tools on the building machine.
- `system.stateVersion` is intentionally not editable from the settings menu and must stay at its initial release value.

## Sources

- `modules/07-system/01-configuration.nix`
- `modules/backend/01-system/01-configuration-backend.nix`
- `modules/backend/01-system/12-derived-kernel.nix`
- `modules/07-system/00-imports.nix`
- `docs/02-settings-menu.md` in `ojuny-template`
