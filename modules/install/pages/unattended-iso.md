# Unattended ISO install

> Status: untested. The build script and install service exist, but no unattended install has been completed. The image has not been run on hardware.

## What this covers

Build an unattended installer ISO from the desktop template, a minimal or custom fork, or a local checkout; choose online, offline or discovery; configure the target disk, firmware, account, encryption and optional second `/home` drive; boot it; and verify the installed system. It does not cover the attended Calamares image, the terminal minimal installer, or deploying to a machine that already runs NixOS.

## Before you start

- `x86_64-linux` or `aarch64-linux` with Nix and flakes enabled, and network access for the build.
- A target disk identified by a stable path, preferably `/dev/disk/by-id/...`. With the default disk setting `auto`, the installer selects an eligible disk at boot and requires a console choice when more than one remains.
- A backup. The configured target disk is wiped after a countdown and the install cannot be undone.
- A decision on firmware: `auto`, `efi` or `bios`. `bios` is accepted only for `x86_64-linux`. The firmware setting is fixed when the ISO is built, and the image supports the chosen layout.
- A template URL, flake reference, or local path to a template checkout. Without one, the bundled desktop template is used.
- The account name, optional full name, password and optional SSH keys.
- An 8 GB USB key for the offline image. Offline images are checked against 8,000,000,000 bytes.
- A wired network connection for online, discovery and firmware-dependent package access. The unattended service does not configure Wi-Fi.

## Build the image

Run the settings wrapper from the installer flake:

```sh
nix run github:ojuny-project/ojuny-installer#make-unattended-iso
```

With no arguments on a terminal, it shows an interactive flow: target system, ISO variant, template URL or path, branch (for a git template), target disk, firmware, mode, account and locale prompts, optional home drive, swap, root encryption, account password, SSH keys, final action and output directory. Pressing Enter accepts defaults.

Skip the variant menu with one flag:

```sh
nix run github:ojuny-project/ojuny-installer#make-unattended-iso -- --online
nix run github:ojuny-project/ojuny-installer#make-unattended-iso -- --offline
nix run github:ojuny-project/ojuny-installer#make-unattended-iso -- --discovery
nix run github:ojuny-project/ojuny-installer#make-unattended-iso -- --system aarch64-linux --online
```

`--dry-run` prints the settings JSON and the `nix build` command without building. `--interactive` shows the interactive menu even when flags are given. The wrapper passes the template through `--override-input ojuny-template`, so a fork URL or local path is used directly with no clone or repository edit before the build. `--template` and `--flake` take the same value.

For git templates, `--branch NAME` selects a branch. For `github:` and `gitlab:` refs, the branch is appended to the ref; for `git+`, `http`, `https`, `ssh` and `git@` refs, it is passed as `ref=NAME`. An empty branch uses the repository default. `--branch` is rejected with a local template path. Interactive mode lists branch names reported by `git ls-remote --heads` for a git URL, and any branch name can still be typed. The installed flake's initial git repository is moved to this branch after its first commit.

The wrapper writes the ISO to the output directory, default `./result-unattended/`, then prints the ISO path, size and sha256 checksum. It does not copy a changed file name unless the build produced one; check that the directory contains one `.iso`. A size above 7,400,000,000 bytes prints a warning that an 8 GB USB key may not fit it.

The flake also exposes `.#unattended-iso`, `.#unattended-iso-discovery` and `.#unattended-iso-offline` with default settings. Use the wrapper when disk, account, firmware, branch or home drive settings are not the defaults.

### Options

The wrapper usage at this revision includes:

| Option | Meaning |
| --- | --- |
| `--template URL\|PATH`, `--flake URL\|PATH` | Template fork or local template checkout used through `--override-input` |
| `--system x86_64-linux\|aarch64-linux` | Target system, default is the host system |
| `--branch NAME` | Branch of a git template; not supported with a local template path |
| `--disk DEVICE\|auto` | Target disk, default `auto` selects at boot |
| `--firmware auto\|efi\|bios` | Target firmware, default `auto` |
| `--mode custom\|bundled` | Use the template's preparation or the ISO helper; default `bundled` |
| `--host NAME` | Hostname, default `ojuny` |
| `--username NAME` | Account name, default `user` |
| `--full-name NAME` | Account description, default `Primary account` |
| `--shell SHELL` | `zsh`, `bash` or `fish`; empty uses the template default |
| `--timezone ZONE` | Time zone, default `UTC` |
| `--locale LOCALE` | Locale, default `en_US.UTF-8` |
| `--keymap KEYMAP` | Console keymap, default `us` |
| `--swap-size SIZE` | Swap partition size, `0` disables it; default `0` |
| `--home-mode MODE` | `none`, `reformat` or `existing`; default `none` |
| `--home-disk DEVICE` | Whole disk for `reformat`; required for that mode |
| `--home-partition DEV` | Existing partition for `existing`; required for that mode |
| `--home-filesystem FS` | `ext4`, `btrfs`, `xfs` or `f2fs` for `reformat`; default `ext4` |
| `--home-encrypt` | Encrypt a reformatted home drive with LUKS2 |
| `--home-passphrase PASS` | LUKS passphrase for the home drive or an existing LUKS home; empty reuses the root passphrase when root is encrypted |
| `--encrypt` | Enable LUKS2 root encryption |
| `--encryption-passphrase PASS` | LUKS passphrase; prompted when `--encrypt` is used without one |
| `--ssh-key KEY` | SSH public key; repeatable |
| `--confirm-seconds N` | Countdown before wiping, default `10` |
| `--final-action reboot\|poweroff` | Action after install, default `reboot` |
| `--clone-relative PATH` | Path under the user's home, default `repos/nix-flake` |
| `--state-version VER` | State version for generated configuration, default `26.11` |
| `--output DIR` | Output directory, default `./result-unattended` |
| `--online`, `--offline`, `--discovery` | ISO variant flags; `--offline` and `--discovery` are mutually exclusive |
| `--dry-run` | Print settings and build command only |

Settings stay in a temporary flake input and never enter the template repository. The account password is hashed with `mkpasswd` (yescrypt, falling back to sha-512) before the build; plain text is not written to the template. LUKS passphrases are written into the image's settings and stored on the live ISO with mode `0600`. In bundled mode with no password, the wrapper sets a locked password hash and the installer sets `users.allowNoPasswordLogin` if no password and no SSH key are configured.

### Settings semantics

- `mode`: `custom` or `bundled`. Both write the account, hostname and hardware into the installed flake. `custom` prefers the template's own preparation applications; `bundled` uses the ISO helper.
- `disk`: `auto` or a block device, preferably `/dev/disk/by-id/...`. An explicit `/dev/...` value skips the boot-time candidate menu but is still validated against the same filters before `disko` runs.
- `firmware`: `auto`, `efi` or `bios`. `bios` is accepted only on `x86_64-linux`; `aarch64-linux` builds reject `bios` and use UEFI.
- `shell`: empty passes no shell. The template's pre-generate application decides the default; `ojuny-template` sets zsh and `ojuny-minimal-template` leaves it out so NixOS uses bash.
- `home`: `mode` is `none`, `reformat` or `existing`; `disk` is a whole disk for `reformat`; `partition` is an existing partition for `existing`; `filesystem` is ext4, btrfs, xfs or f2fs for `reformat`; `encrypt` wraps a reformatted home in LUKS2; `passphrase` is the LUKS passphrase for a reformatted encrypted home or an existing LUKS home.
- `swapSize`: `0` disables swap. A non-zero value creates an optional swap partition.
- `templateBranch`: branch selected with `--branch`, empty for the template default. The initial git repository is moved to this branch after the first commit.

## Write and boot

Write the ISO with Etcher or Rufus, or another image writer run from a temporary shell. Boot the target machine from the key. The live image boots to a console and starts `ojuny-unattended-install` as a service.

The service waits for the target disk, checks that it is not mounted, and waits through `confirmSeconds` before wiping it. The countdown is the last chance to stop the install. There is no interactive installer on the target.

### Disk and firmware selection

With `disk = "auto"` and `firmware = "auto"` (the defaults), the installer lists whole internal disks and rejects any disk that is:

- removable or connected over USB;
- read-only;
- smaller than 8 GiB;
- the live install medium;
- mounted or containing a mounted partition.

Existing partitions, including a vfat ESP and a previous system, do not make a disk ineligible; the target is always wiped. If exactly one eligible disk remains, it is selected after the countdown. If several remain, the installer shows a console menu with device path, size and model and requires an explicit number. If none remain, it fails to a shell on tty1. `disko` is invoked with `--yes-wipe-all-disks`, so the wipe gets no further console prompt.

Firmware is selected from `/sys/firmware/efi`: systemd-boot on UEFI, GRUB on BIOS. BIOS is valid only on `x86_64-linux`; `aarch64-linux` builds and the unattended runtime reject `bios`. The disko layout creates the ESP on both systems and adds the 1 MiB BIOS boot partition only on `x86_64-linux`. The generated hardware module sets `nixpkgs.hostPlatform` from the live installation architecture so the installed flake matches the ISO. The generated host block does not hardcode a system; the host platform comes from `system-hardware`.

## What the install does

1. The live ISO boots to a console and starts `ojuny-unattended-install`.
2. The service selects the target disk, validates it and waits through `confirmSeconds`.
3. `disko` creates a GPT layout with an ESP, an ext4 root or a LUKS2-encrypted ext4 root, and an optional swap partition. On `x86_64-linux` the layout also creates the 1 MiB BIOS boot partition; the `aarch64-linux` layout is EFI-only and has no BIOS boot partition.
4. When the home mode is `reformat` or `existing`, the selected home disk or partition is prepared and mounted at `/mnt/home`. `reformat` destroys the selected whole disk and creates one GPT partition. `existing` keeps the partition and accepts ext4, btrfs, xfs and f2fs, or LUKS with a passphrase. LUKS is optional for `reformat`. When the root is also LUKS2-encrypted, the home LUKS key uses the root passphrase; if an existing LUKS home has a different passphrase, that passphrase opens it and the root passphrase is added as a second key using a temporary mode-0600 key file that is deleted immediately. The primary user directory is normalized to owner `1000:100`, mode `0700` before the flake is copied. The home mount exists before hardware generation, so the generated hardware module records `fileSystems."/home"`. The home disk is added to the generated disko layout when a home drive is selected. vfat and NTFS home partitions are rejected.
5. The flake snapshot is copied to `/mnt/home/<user>/repos/nix-flake`. The installed location is `ojuny.repoPath`, projected to `/etc/ojuny/flake-path`. `/etc/ojuny/flake` on the ISO is the bundled template source, not the installed flake location.
6. `regenerate-hardware` writes the facter report and hardware data for the target.
7. The installer replaces the discovered `system-hardware` module, or `modules/00-hardware.nix`, with a generic hardware module that contains the disko layout and bootloader. The installed system keeps the layout for future redeployments. The user module is the only other generated file.
8. The copy is initialized as a git repository, committed, and moved to `templateBranch` when it is set.
9. `nixos-install --flake /mnt/home/<user>/repos/nix-flake#<host>` installs the system.
10. `~/.config/nix-settings-gui/config.json` is written and the flake is changed to the target user's ownership.
11. The machine reboots or powers off according to `finalAction`.

Build parallelism is capped from `MemTotal` the same way as the attended installer: one job and one core below 8 GiB, one job and up to two cores below 24 GiB, one job and up to four cores below 48 GiB, then up to two jobs and four cores. The same `max-jobs` and `cores` values apply to the target build and `nixos-install`.

The installer writes a timestamped log to `~/ojuny-install.log` on the installed system. It contains the installer phases and the `nixos-install` output.

The discovery variant runs `nix-cache-discovery` on port 5055 and points the install service at the local cache. The service waits for the local cache instead of the public cache. If no peer answers, the install continues and falls back to the normal substituters; a slow discovery install is not a failed install. See [Offline and discovery images](offline-and-discovery.md).

## Verify

After the machine restarts, log in with the configured account and check the flake and generated files. Paths assume the desktop template layout; another template may place modules according to the flake contract.

```sh
ls ~/repos/nix-flake/modules/07-system/00-hardware.nix
ls ~/repos/nix-flake/modules/07-system/facter.json
ls ~/repos/nix-flake/modules/01-users/01-user.nix
git -C ~/repos/nix-flake log --oneline
ojuny flake validate
ls ~/ojuny-install.log
```

Expected: the generated modules exist, the hardware module contains the disko layout, the repository has the commits the installer created, and the flake evaluates. The repository's own hardware checklist asks for a boot test, a desktop start, a check that `00-hardware.nix` contains the disko layout, and a check that `disko`, `deploy-rs` and `nixos-anywhere` remain installed. No transcript of these checks is recorded.

To apply a later configuration change on the installed system, use `sudo ojuny rebuild boot` for the boot default or `sudo ojuny rebuild` to switch the running system.

## If it fails

- The service waits for the disk and never starts: the configured path does not exist or the disk is already mounted. Power off, reconnect the disk, and check the path against `/dev/disk/by-id/`.
- No eligible disk remains at boot: the disk may be removable, USB, read-only, smaller than 8 GiB, the live medium, or mounted. None of these can be selected automatically.
- The discovery variant cannot find a peer: the install continues against normal substituters. A slow install on the discovery image is not a failed install.
- `nixos-install` or preparation fails: the service prints the error and starts a shell on tty1. The target is not rebooted automatically, and a failure after disko starts leaves the target partly written. Wipe the target and repeat the install.
- The installed system does not boot: check the firmware mode against the mode chosen at build time. An EFI image on a BIOS-only machine, or the reverse, cannot boot.
- The ISO build fails because a custom template needs paths absent from the offline store: rebuild with network or a cache, or add the missing inputs to the template closure.

## Limits

- No unattended run is recorded at this revision. The hardware checklist has not been executed, so boot, desktop start and redeployment are unverified.
- The image supports `x86_64-linux` and `aarch64-linux`. BIOS is supported only on `x86_64-linux`; `aarch64-linux` is UEFI-only. Firmware is fixed at ISO build time.
- The configured disk is wiped without an interactive installer. The service does not configure Wi-Fi.
- The online and discovery variants need network access. The offline image is significantly larger and covers the default full system; unusual hardware modules, out-of-tree drivers, optional patches and custom template paths absent from the live store may still need network or a cache.
- The optional home drive is selected at build time. Reformat destroys the selected whole disk and creates one GPT partition; existing keeps the partition and accepts ext4, btrfs, xfs or f2fs, or LUKS with a passphrase. LUKS is optional for reformat; when root is LUKS2-encrypted, `/home` uses the same passphrase unless an existing LUKS home supplies a different one. vfat and NTFS home partitions are rejected.
- The ISO installs the flake snapshot it was built from. Changing the template requires rebuilding the ISO.
- The live images import `nixos/debug.nix`, a temporary SSH and troubleshooting probe, documented to be removed before release.

## Sources

- [Unattended install flow and settings](https://github.com/ojuny-project/ojuny-installer/blob/main/docs/unattended-install.md)
- [ojuny-installer README](https://github.com/ojuny-project/ojuny-installer#readme)
- [make-unattended-iso wrapper](https://github.com/ojuny-project/ojuny-installer/blob/main/scripts/make-unattended-iso.sh)
- [Offline install images](https://github.com/ojuny-project/ojuny-installer/blob/main/docs/offline-install.md)
- [ojuny-template flake module contract](https://github.com/ojuny-project/ojuny-template/blob/main/docs/12-flake-module-contract.md)
