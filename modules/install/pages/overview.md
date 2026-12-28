# Install routes overview

> Status: multiple install routes exist, but no route has a recorded end-to-end install on hardware. The desktop template and both ISO installers are marked untested; the Pro, Console and Home Server installers are draft scope only.

## What this covers

Ojuny can be installed through several routes. They share one template module contract and one configuration location, but start from different media and handle disk setup differently. This page lists the routes, the common template contract, and the rules for temporary tools and rebuilds.

Installation always goes through an Ojuny template. The installer prepares a clone of the template, writes the machine-specific modules into it, installs the system, and leaves the flake in the user's home directory as a git repository.

## Route map

| Route | Starting point | Media | Architectures | Status |
| --- | --- | --- | --- | --- |
| Attended ISO | Blank disk, replacement partition, or alongside an existing system | Calamares live ISO, online, discovery, or offline | `x86_64-linux`, `aarch64-linux` | ISOs build and the attended image boots in QEMU; no install completed |
| Unattended ISO | Whole target disk, configured at build time | Live ISO, online, discovery, or offline | `x86_64-linux`, `aarch64-linux` | Build script and service exist; no run completed |
| Minimal installer | Erase disk or largest free region | Console TUI live ISO, online or discovery | `x86_64-linux` | ISO and checks build; no hardware install completed |
| Setup script | NixOS already installed and booting | None; runs on the target | Template-dependent, `x86_64-linux` and `aarch64-linux` for the desktop template | Scripts exist; no full run recorded |
| nix-connect | Live target booted from the deploytarget ISO | USB ISO plus LAN | Deploy target ISO is `x86_64-linux` | Install, deploy, update, pairing, keys and publish implemented |
| Persistent live image | USB stick, built from a configured template | Bootable USB image | `x86_64-linux`, `aarch64-linux` | Mechanism documented as implementation in progress |
| Draft product installers | Pro, Console and Home Server appliances | Planned ISO variants | `x86_64-linux` in draft scope | Nothing built; DRAFT scope only |

Detailed pages cover the [attended ISO](attended-iso.md), [unattended ISO](unattended-iso.md), [minimal installer](minimal-installer.md), [offline and discovery images](offline-and-discovery.md), [setup script](setup-script.md), and [nix-connect](nix-connect.md).

## Common template contract

Install tools find generated content by the flake module it declares, not by a fixed directory path. A fork may keep the desktop layout, flatten the tree, or use another layout, as long as the module names and collection match.

| Generated content | Module name | Fallback path when the module does not exist |
| --- | --- | --- |
| System settings | `flake.modules.nixos.system-configuration` | `modules/00-configuration.nix` |
| User account | `flake.modules.nixos.users` | `modules/00-user.nix` |
| Host imports | `flake.modules.nixos.host-imports` | `modules/00-imports.nix` |
| Hardware | `flake.modules.nixos.system-hardware` | `modules/00-hardware.nix` |
| Bootloader | `flake.modules.nixos.system-bootloader` | Same file as hardware |
| Hardware quirks | `flake.modules.nixos.system-hardware-quirks` | `modules/backend/00-hardware-quirks.nix` |
| Host registration | `flake.nixosConfigurations.<host>` | `modules/00-host.nix` |
| Facter report | No module | `modules/facter.json` |
| Multiboot switch | `ojuny.multiboot.enable` | Feature stays off |
| Live image base | `flake.modules.nixos.liveimg-base` | None; required by `ojuny-liveimg` |

When a module exists, the tool rewrites that file and keeps its name and location. When it does not exist, the tool writes the fallback path under `modules/`. Generated files that the tool writes carry the expected shape; hand-written template pages are not edited. A generated users module carries the `@menu` and `@option` header that the settings GUI expects, while the generated hardware module has no menu header.

Templates can also expose preparation applications. Installers use an application when present and fall back to their own bundled preparation when absent, provided the ISO was built with the matching template shape. Omni-compatibility is not guaranteed across templates of different shapes.

| Application | Purpose |
| --- | --- |
| `prepare-repo` | Prepare a clone in place or copy a template into an empty root: write user, host, configuration and imports. Accepts `--root`, `--username`, `--fullname`, `--hashed-password`, `--shell`, `--hostname`, `--state-version`, `--clone-relative`, `--timezone`, `--locale`, `--keymap`, `--force` and `--non-interactive`. |
| `regenerate-hardware` | Write the hardware and bootloader modules and the facter report for the target. Accepts `--root`, `--target-root`, `--firmware`, `--boot-device` and `--extra-boot-config`. |
| `ojuny-bootorder` | Save, restore or install the firmware boot order (optional). |

nix-connect treats a flake as an Ojuny template only when both `prepare-repo` and `regenerate-hardware` are present. `ojuny-bootorder` is optional.

`ojuny.repoPath` is the single source of truth for the installed flake location. It defaults to `repos/nix-flake` under the primary user's home, and the running system projects it to `/etc/ojuny/flake-path`. Installers copy the prepared tree to `/home/<user>/repos/nix-flake` unless the template or settings select another clone-relative path.

## Temporary tools and rebuilds

Tools for building images, writing USB media, inspecting disks and running the setup apps can be run without adding them to the system. Use `nix run` for a flake application, `nix shell` for a temporary package shell, or the Ojuny CLI's `ojuny shell` and `ojuny build` wrappers where `ojuny` is available.

```sh
nix run github:ojuny-project/ojuny-template#setup
nix run github:ojuny-project/ojuny-installer#make-unattended-iso -- --online
nix shell nixpkgs#gnome-disk-utility
```

Installation routes write the flake and apply the initial system. On an installed Ojuny system, apply later configuration changes with the `ojuny` CLI:

```sh
sudo ojuny rebuild boot     # build and make the new generation the boot default
sudo ojuny rebuild          # build and switch the running system now
```

`ojuny rebuild` is the switch action. It resolves the flake path from `--flake`, `OJUNY_FLAKE`, `~/.config/nix-settings-gui/config.json`, or the current Git root. `sudo ojuny rebuild boot` is the boot-mode equivalent of the rebuild the template setup app offers; use it when the running session should stay untouched until the next boot.

## What the installers share

- EFI installs use systemd-boot and BIOS installs use GRUB. BIOS is available only on `x86_64-linux`; `aarch64-linux` images are UEFI-only.
- The attended and unattended installers both offer an optional second drive for `/home`, either reformatted with one GPT partition or reused as an existing ext4, btrfs, xfs or f2fs partition. LUKS2 is optional for a reformatted home drive and supported for an existing LUKS home.
- The minimal installer uses the same home-drive modes, creates its own 4 GiB ESP, and supports LUKS2 for root and for the optional home drive.
- None of the unattended or minimal routes configures Wi-Fi. Use a wired connection for online and discovery installs, or join wireless after first boot.
- Offline images cover the default full system. Unusual hardware modules, out-of-tree drivers, optional patches and custom template paths absent from the live store can still need network or a cache.
- Secure Boot is not enabled by the installers. It is an optional post-install step on UEFI systems that already boot with systemd-boot.

## Draft product installers

Three product installers exist only as DRAFT scope documents. Their repositories contain no built images or installer implementation at the time of writing.

- `ojuny-pro-installer` plans attended online, offline and discovery ISOs plus an unattended ISO with a declarative answer file. It installs the Pro template by default, allows another Ojuny template, and plans GNOME layout presets (default, Windows-like, macOS-like), explicit LUKS2 and Secure Boot choices, a security baseline summary and reboot into GDM. Scope limits: `x86_64-linux` only, no Wi-Fi in unattended installs, no NTFS resize or BitLocker handling, no automatic Secure Boot enrollment, no Fleet enrollment, no custom Pro package repository.
- `ojuny-console-installer` plans the same online, offline, discovery and unattended ISO variants, a possible raw disk image, a minimal prompt flow that installs the Console template, optional disk encryption, console account auto-login, display mode choice, Steam Big Picture first boot, controller pairing and optional `nix-web-gui` enablement. Scope limits: `x86_64-linux` only, unattended wipes the disk, no Wi-Fi, no Steam account provisioning or game install automation, no Secure Boot enrollment, no handheld support in first scope.
- `ojuny-home-server-installer` plans the same ISO variants and a raw disk image for small-form-factor hardware, with a small-question journey to the web panel login: system disk selection, optional encryption, hostname and network, first administrator, optional data disks, panel URL and one-time setup token, then a browser first-run wizard. Scope limits: `x86_64-linux` only, unattended wipes the selected system disk, no Wi-Fi, no automatic port forwarding, no high availability or cluster install, no data recovery or cloud service.

The Console and Home Server templates themselves are implemented and can already be installed through the generic routes (ISO installers, minimal installer, nix-connect, or the template setup app on existing NixOS). The draft installers are not required for that.

## Limits

- No install route has a recorded end-to-end run on hardware. Attended and unattended installer documentation lists pending test rows; the minimal installer has scripted QEMU tests and static checks, not a completed hardware install; the desktop template has no recorded full setup run.
- The live, discovery and offline Calamares ISOs import `nixos/debug.nix`, a temporary SSH and troubleshooting probe, and the minimal installer imports the same probe for testing. The probe is documented to be removed before release and should not be treated as a product feature.
- The Pro, Console and Home Server installers are drafts with no code or images. Their planned variants, flows and limits describe scope, not available commands.
- `ojuny-liveimg` requires `flake.modules.nixos.liveimg-base` in the template and has no fallback. Its mechanism document is marked implementation in progress.
- Installation writes to disks destructively. Back up data first and verify the selected target by stable path such as `/dev/disk/by-id/...` where the route allows it.

## Sources

- [ojuny-installer README](https://github.com/ojuny-project/ojuny-installer#readme)
- [ojuny-installer unattended, attended and offline docs](https://github.com/ojuny-project/ojuny-installer/tree/main/docs)
- [ojuny-minimal-installer README](https://github.com/ojuny-project/ojuny-minimal-installer#readme)
- [ojuny-template flake module contract](https://github.com/ojuny-project/ojuny-template/blob/main/docs/12-flake-module-contract.md)
- [ojuny-liveimg README](https://github.com/ojuny-project/ojuny-liveimg#readme)
- [nix-connect README](https://github.com/ojuny-project/nix-connect#readme)
- Repository DRAFT files: `ojuny-pro-installer/DRAFT.md`, `ojuny-console-installer/DRAFT.md`, `ojuny-home-server-installer/DRAFT.md`
- [ojuny-cli README](https://github.com/ojuny-project/ojuny-cli#readme)
