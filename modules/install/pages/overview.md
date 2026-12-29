# Install routes overview

> Status: multiple install routes exist, but no route has a recorded end-to-end install on hardware. The desktop template and both ISO installers are marked untested; the Pro, Console and Home Server installers are draft scope only.

## What this covers

Ojuny can be installed through several routes. They share one template module contract and one configuration location, but start from different media and handle disk setup differently. This page lists the routes, the shared install rules, temporary tool guidance and draft installers.

Installation always goes through an Ojuny template. The installer prepares a clone of the template, writes the machine-specific modules into it, installs the system, and leaves the flake in the user's home directory as a git repository. Generated modules, fallback paths, preparation applications and `ojuny.repoPath` are defined by the flake contract; see the `Flake module contract` page in the `core` module. Rebuild command semantics are on the `Build and rebuild` page in the `cli` module.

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

## Shared install rules

- EFI installs use systemd-boot and BIOS installs use GRUB. BIOS is available only on `x86_64-linux`; `aarch64-linux` images are UEFI-only.
- The attended, unattended and minimal installers do not configure Wi-Fi. Use a wired connection for online and discovery installs, or join wireless after first boot.
- Offline image coverage, network boundaries and size thresholds are on the `Offline and discovery images` page in the `install` module.
- Secure Boot is not enabled by the installers. It is an optional post-install step on UEFI systems that already boot with systemd-boot.
- Candidate target disks are whole internal disks. Unless a route states a replacement, target selection rejects removable or USB disks, read-only disks, disks smaller than 8 GiB, the live medium, and mounted disks or disks with mounted partitions.
- Installer swap is optional and separate from root LUKS, and is not encrypted by the installers. Route pages list the available swap choices or flags.
- Windows dual-boot, NTFS shrinking and ESP layout are on the `Multiboot` page in the `multiboot` module.

### Second home drive and LUKS

- The optional `/home` drive has three modes: `none` keeps `/home` on root and is the default; `reformat` destroys one whole disk, writes one GPT partition and formats it as ext4, btrfs, xfs or f2fs; `existing` mounts an ext4, btrfs, xfs or f2fs partition without formatting, or opens an existing LUKS partition. There is no home RAID, LVM, ZFS or multi-device btrfs. vfat, NTFS and other filesystems without POSIX ownership are rejected.
- LUKS2 is optional for root and for a reformatted home drive. A reformatted home with plain root requires a home passphrase; with encrypted root it reuses the root passphrase. An existing LUKS home uses its own passphrase, or the root passphrase when root is encrypted and the home passphrase is omitted. If the two passphrases differ, the existing home passphrase opens the partition and the root passphrase is added as a second key through a temporary mode-0600 file that is deleted immediately.
- The boot passphrase is prompted by initrd and no persistent home key file is written. On `x86_64-linux` BIOS with encrypted root, GRUB uses `/boot/crypto_keyfile.bin` (512 bytes, mode `0600`) on the unencrypted ESP.
- The target disk, live medium, mounted devices, removable or USB media, the ESP and unsupported filesystems are refused for the home drive; each route also applies its own filters.
- The home drive is mounted before hardware generation, so the generated hardware module records `fileSystems."/home"`. An empty filesystem gets `/home/<user>` created. The primary user directory is normalized to mode `0700` and owner `1000:100`; a single existing differently named top-level directory is renamed, and multiple top-level directories with no matching user stop with a named error.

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

See the `Build and rebuild` page in the `cli` module for command semantics, flake resolution and rebuild modes.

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
