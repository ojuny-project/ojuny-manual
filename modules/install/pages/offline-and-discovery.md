# Offline and discovery images

> Status: offline and discovery ISO targets build and are covered by size and configuration checks. No offline or discovery install has been recorded on hardware. The persistent live image mechanism is marked implementation in progress. The Pro, Console and Home Server installer repositories plan offline and discovery variants but contain only DRAFT scope today.

## What this covers

The non-online install routes: attended and unattended offline ISOs that carry the full system closure, and discovery ISOs that pull from LAN cache peers. It covers build commands, store contents, size limits, network boundaries, discovery fallback and limits. The persistent USB live image is a separate route; see the `Ojuny Live Image` page in the `ojuny-liveimg` module. The screen flows are on the [attended ISO](attended-iso.md), [unattended ISO](unattended-iso.md) and [minimal installer](minimal-installer.md) pages.

## Offline ISO targets

The Calamares installer flake exposes six ISO targets per architecture. The offline pair are separate full-system targets:

- `packages.<system>.ojuny-iso-offline` for the attended Calamares image.
- `packages.<system>.unattended-iso-offline` for the unattended image.

The flake configurations are `nixosConfigurations.ojuny-iso-offline` and `nixosConfigurations.ojuny-unattended-offline` on `x86_64-linux`, with `-aarch64` counterparts on `aarch64-linux`. The six ISOs are separate per-architecture images. `aarch64-linux` artifact base names include `-aarch64-linux` and output file names include `-aarch64`; `x86_64-linux` output names stay unchanged.

The minimal installer has no offline closure or offline target. Its two ISOs are the online image and the discovery image.

### Build offline images

Attended offline ISO:

```sh
nix build .#packages.x86_64-linux.ojuny-iso-offline
nix build .#packages.aarch64-linux.ojuny-iso-offline
```

Unattended offline ISO:

```sh
nix run .#make-unattended-iso -- --offline \
  --system aarch64-linux \
  --flake "$HOME/repos/my-template" \
  --disk /dev/disk/by-id/...
```

The unattended target system defaults to the host, the template defaults to the desktop template, and the image is copied to `result-unattended/`. The attended image lands under `result/iso/*.iso`. See [Unattended ISO install](unattended-iso.md) for the full wrapper option set.

### Size limit

Offline images are significantly larger than online images. An 8 GB USB key has about 7.4 GiB usable. The installer flake check enforces a hard limit of 8,000,000,000 bytes and warns at 7,400,000,000 bytes. Check a built image with:

```sh
scripts/check-iso-size.sh path/to/image.iso
```

If an image is too large, the documented reduction order is: remove the latest-kernel target first, then extra bootloader packages, then non-default shell and locale extras. Do not remove the full system or the main target closure.

### What the offline store contains

- The full live system closure from the full-system target.
- The installed target toplevel and its `.drvPath`.
- The latest-kernel target toplevel and its `.drvPath`.
- GRUB, `grub2_efi` and `efibootmgr` for the `x86_64-linux` boot paths; `aarch64-linux` carries `efibootmgr` and uses the systemd-boot EFI path.
- `x86_64-linux` microcode packages on `x86_64-linux` only.
- `fish` and `glibcLocales` for the install-time choices.
- A target closure that matches the image architecture.

The image does not include the full build-dependency closure. Including it pulls in sources, `-dev` and `-man` outputs and can add tens of GiB. Add a specific path only when a manual offline test reports it missing.

Hardware is generated at install time. The prebuilt target uses a generic hardware module with the target architecture's `nixpkgs.hostPlatform`. The package closure matches; the final toplevel and initrd are built locally from the offline store. Squashfs compression uses the x86 BCJ filter only on `x86_64-linux`; `aarch64-linux` uses architecture-neutral xz settings. The generated preload path list is selected per system and the `aarch64-linux` image does not include the x86 preload list.

### Offline network boundary

The offline images carry the target closure and the template's locked flake inputs, so the default full-system install runs without network. The offline preload copies the flake inputs and the target system toplevels, not the build frontier. The ISO store keeps the frontier and the live store remains the substituter, so build-time paths are copied on demand instead of being pushed to the target up front.

Unusual hardware modules, out-of-tree drivers, optional patches and a custom template that needs paths absent from the live store still need network or a cache. The offline and discovery routes follow the shared installer Wi-Fi rule on the `Install routes overview` page. On `aarch64-linux`, target derivations built locally copy build inputs, including source trees, `-dev` outputs and build-time toolchains, into the target store; those paths remain during install, so the target disk must have room for the build frontier in addition to the installed system closure.

### Options, firmware and verification on offline images

Offline images use the same install options, screen flow, home drive modes and LUKS2 rules as the online variant of their route; shared BIOS/firmware and home/LUKS rules are on the `Install routes overview` page, and route-specific flags are on the [attended ISO](attended-iso.md) and [unattended ISO](unattended-iso.md) pages.

For verification after an offline install, check that the install completes without network access, the installed system boots, the desktop starts where the template has one, and `sudo ojuny rebuild` succeeds on the installed system without network. The generated hardware module should record the layout, including `fileSystems."/home"` when a home drive was selected, and LUKS devices should prompt for their passphrases at boot. The install log is at `~/ojuny-install.log` on the installed system.

If an offline install fails, check the size limit above and whether the template needs a path absent from the offline store under Offline network boundary. Route-specific failure handling is on the attended and unattended pages.

### Offline hardware matrix

The installer repository lists this manual hardware matrix for offline images:

- Attended, EFI, ext4, network disconnected.
- Attended, EFI, LUKS, network disconnected.
- Attended, BIOS, ext4, network disconnected.
- Attended, BIOS, LUKS, network disconnected.
- Unattended, EFI, ext4, custom and bundled, network disconnected.
- Unattended, EFI, LUKS, custom and bundled, network disconnected.
- Unattended, BIOS, ext4, custom and bundled, network disconnected (`x86_64-linux` only).
- Unattended, BIOS, LUKS, custom and bundled, network disconnected (`x86_64-linux` only).
- Attended and unattended, EFI, `aarch64-linux`.

For each case the checklist uses the verification checks under Options, firmware and verification. No row is recorded as run.

## Discovery images

Discovery images are small live environments that use `nix-cache-discovery` to find Ojuny cache peers on the same LAN and pull closures from them instead of rebuilding or downloading from the public cache alone.

| Route | Discovery target | Architecture |
| --- | --- | --- |
| Attended Calamares | `packages.<system>.ojuny-iso-discovery` | `x86_64-linux`, `aarch64-linux` |
| Unattended | `packages.<system>.unattended-iso-discovery` | `x86_64-linux`, `aarch64-linux` |
| Minimal terminal installer | `packages.x86_64-linux.ojuny-minimal-iso-discovery` | `x86_64-linux` |

The attended discovery image runs `nix-cache-discovery` and points the installer at the local cache. The unattended discovery ISO runs `nix-cache-discovery` on port 5055 and points the install service at the local cache; the service waits for the local cache instead of the public cache. The minimal discovery ISO runs `nix-cache-discovery` and uses the local daemon as its only substituter; it needs a reachable LAN cache peer that holds the template closures. Without a reachable peer or a peer holding the closure, all three fall back to normal substituters such as `cache.nixos.org` and behave like the online image. A slower install without a peer is not a failed install.

Discovery images still need a wired network connection to reach peers and the fallback cache; the shared Wi-Fi rule is on the `Install routes overview` page.

## Persistent live image

`ojuny-liveimg` builds a bootable persistent USB image from a configured Ojuny template. It is a live USB route rather than an installer to an internal disk: the OS runs from a read-only partition with an overlay, and `/home` lives on a separate partition. The build, install, update, sizing, storage layout, runtime model and `flake.modules.nixos.liveimg-base` template contract are on the `Ojuny Live Image` page in the `ojuny-liveimg` module. The mechanism is marked implementation in progress and the module has no fallback when missing.

## Draft product installer variants

The Pro, Console and Home Server installer DRAFT files each plan offline and discovery variants alongside their online and unattended flows. Nothing is built in those repositories. Their scope and limits are on the `Install routes overview` page. The generic offline and discovery ISOs cannot install those product-specific templates selectively; use the generic routes with those templates or wait for the draft installers.

## Limits

- No offline or discovery install run is recorded on hardware. The manual offline hardware matrix is pending.
- Size, network coverage and discovery fallback limits are under Size limit, Offline network boundary and Discovery images above.
- The persistent live image route and its fixed OS partition size, booted-stick update restriction and transient changes outside `/home` and `/var/lib/nixos` are described on the `Ojuny Live Image` page in the `ojuny-liveimg` module.
- The Pro, Console and Home Server installer offline and discovery variants are drafts with no code or images; see the `Install routes overview` page.

## Sources

- [Offline install images](https://github.com/ojuny-project/ojuny-installer/blob/main/docs/offline-install.md)
- [ojuny-installer README](https://github.com/ojuny-project/ojuny-installer#readme)
- [Unattended install ISO](https://github.com/ojuny-project/ojuny-installer/blob/main/docs/unattended-install.md)
- [ojuny-minimal-installer README](https://github.com/ojuny-project/ojuny-minimal-installer#readme)
- [ojuny-minimal-installer limits](https://github.com/ojuny-project/ojuny-minimal-installer/blob/main/docs/limits.md)
- [ojuny-liveimg README](https://github.com/ojuny-project/ojuny-liveimg#readme)
- [ojuny-liveimg mechanism](https://github.com/ojuny-project/ojuny-liveimg/blob/main/docs/mechanism.md)
- [ojuny-liveimg template contract](https://github.com/ojuny-project/ojuny-liveimg/blob/main/docs/template-contract.md)
- Repository DRAFT files: `ojuny-pro-installer/DRAFT.md`, `ojuny-console-installer/DRAFT.md`, `ojuny-home-server-installer/DRAFT.md`
