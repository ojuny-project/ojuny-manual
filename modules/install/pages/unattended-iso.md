# Unattended ISO install

> Status: untested. The build script and install service exist, but no unattended install has been completed. The image has not been run on hardware.

## What this covers

Build an unattended installer ISO from the desktop template, a minimal or custom fork, or a local checkout; choose online, offline or discovery; configure the target disk, firmware, account, encryption and optional second `/home` drive; boot it; and verify the installed system. It does not cover the attended Calamares image, the terminal minimal installer, or deploying to a machine that already runs NixOS.

## Before you start

- `x86_64-linux` or `aarch64-linux` with Nix and flakes enabled, and network access for the build.
- A target disk identified by a stable path, preferably `/dev/disk/by-id/...`. With the default disk setting `auto`, the installer selects an eligible disk at boot and requires a console choice when more than one remains.
- A backup. The configured target disk is wiped after a countdown and the install cannot be undone.
- A decision on firmware: `auto`, `efi` or `bios`. The firmware setting is fixed when the ISO is built, and the image supports the chosen layout. Shared BIOS/EFI support is on the `Install routes overview` page.
- A template URL, flake reference, or local path to a template checkout. Without one, the bundled desktop template is used.
- The account name, optional full name, password and optional SSH keys.
- An 8 GB USB key for the offline image; size thresholds are on the `Offline and discovery images` page.
- A wired network connection for online, discovery and firmware-dependent package access.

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

For git templates, `--branch NAME` selects a branch. An empty branch uses the repository default. `--branch` is rejected with a local template path. Interactive mode lists branch names reported by `git ls-remote --heads` for a git URL, and any branch name can still be typed. Branch reference rewriting follows the `Ojuny Live Image` page in the `ojuny-liveimg` module. The installed flake's initial git repository is moved to this branch after its first commit.

The wrapper writes the ISO to the output directory, default `./result-unattended/`, then prints the ISO path, size and sha256 checksum. It does not copy a changed file name unless the build produced one; check that the directory contains one `.iso`. Size thresholds and checks are on the `Offline and discovery images` page.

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
| `--home-passphrase PASS` | LUKS passphrase for the home drive or an existing LUKS home; empty follows the shared LUKS rule on the `Install routes overview` page |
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

Settings stay in a temporary flake input and never enter the template repository. The account password is hashed before the build according to the policy on the `Users and accounts` page in the `users` module; plain text is not written to the template. LUKS passphrases are written into the image's settings and stored on the live ISO with mode `0600`. In bundled mode with no password, the wrapper configures a locked account and the installer sets `users.allowNoPasswordLogin` if no password and no SSH key are configured.

### Settings semantics

- `mode`: both `custom` and `bundled` write the account, hostname and hardware into the installed flake. `custom` prefers the template's own preparation applications; `bundled` uses the ISO helper.
- `disk`: an explicit value skips the boot-time candidate menu but is still validated against the shared target-disk filters before `disko` runs.
- `shell`: empty passes no shell. The template's pre-generate application decides the default; `ojuny-template` sets zsh and `ojuny-minimal-template` leaves it out so NixOS uses bash.
- `templateBranch`: the branch selected by `--branch`; see Build the image.

The home flags map to the shared home drive modes and LUKS rules on the `Install routes overview` page.

## Write and boot

Write the ISO with Etcher or Rufus, or another image writer run from a temporary shell. Boot the target machine from the key. The live image boots to a console and starts `ojuny-unattended-install` as a service.

The service waits for the target disk, checks that it is not mounted, and waits through `confirmSeconds` before wiping it. The countdown is the last chance to stop the install. There is no interactive installer on the target.

### Disk and firmware selection

With `disk = "auto"` and `firmware = "auto"` (the defaults), the installer lists whole internal disks through the shared target-disk filters on the `Install routes overview` page.

Existing partitions, including a vfat ESP and a previous system, do not make a disk ineligible; the target is always wiped. If exactly one eligible disk remains, it is selected after the countdown. If several remain, the installer shows a console menu with device path, size and model and requires an explicit number. If none remain, it fails to a shell on tty1. `disko` is invoked with `--yes-wipe-all-disks`, so the wipe gets no further console prompt.

Firmware is selected from `/sys/firmware/efi`; shared BIOS/EFI support is on the `Install routes overview` page. `aarch64-linux` builds and the unattended runtime reject `bios`. The disko layout creates the ESP on both systems and adds the 1 MiB BIOS boot partition only on `x86_64-linux`. The generated hardware module sets `nixpkgs.hostPlatform` from the live installation architecture so the installed flake matches the ISO. The generated host block does not hardcode a system; the host platform comes from `system-hardware`.

## What the install does

1. `disko` creates a GPT layout with an ESP, an ext4 root or a LUKS2-encrypted ext4 root, and an optional swap partition.
2. When the home mode is `reformat` or `existing`, the selected home disk or partition is prepared and mounted at `/mnt/home` using the shared home drive and LUKS rules on the `Install routes overview` page. The home disk is added to the generated disko layout when a home drive is selected.
3. The flake snapshot is copied to the installed flake location from `ojuny.repoPath`, projected to `/etc/ojuny/flake-path`; see the `Flake module contract` page in the `core` module. `/etc/ojuny/flake` on the ISO is the bundled template source, not the installed flake location.
4. `regenerate-hardware` writes the facter report and hardware data for the target.
5. The installer replaces the discovered `system-hardware` module with a generic hardware module that contains the disko layout and bootloader. The installed system keeps the layout for future redeployments. The user module is the only other generated file.
6. The copy is initialized as a git repository, committed, and moved to `templateBranch` when it is set.
7. `nixos-install --flake /mnt/home/<user>/repos/nix-flake#<host>` installs the system.
8. `~/.config/nix-settings-gui/config.json` is written and the flake is changed to the target user's ownership.
9. The machine reboots or powers off according to `finalAction`.

Build parallelism is capped from `MemTotal` with the same tiers as the attended installer; see the `Attended ISO install` page.

The installer writes a timestamped log to `~/ojuny-install.log` on the installed system. It contains the installer phases and the `nixos-install` output.

The discovery variant runs `nix-cache-discovery` on port 5055 and points the install service at the local cache. The service waits for the local cache instead of the public cache; discovery peer selection, fallback and timing behavior are on the [Offline and discovery images](offline-and-discovery.md) page.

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

To apply a later configuration change, use `sudo ojuny rebuild boot` for the boot default or `sudo ojuny rebuild` to switch immediately; see the `Build and rebuild` page in the `cli` module.

## If it fails

- The service waits for the disk and never starts: the configured path does not exist or the disk is already mounted. Power off, reconnect the disk, and check the path against `/dev/disk/by-id/`.
- No eligible disk remains at boot: check the eligibility filters under Disk and firmware selection.
- The discovery variant cannot find a peer: see the discovery section on the `Offline and discovery images` page.
- `nixos-install` or preparation fails: the service prints the error and starts a shell on tty1. The target is not rebooted automatically, and a failure after disko starts leaves the target partly written. Wipe the target and repeat the install.
- The installed system does not boot: check the firmware mode against the mode chosen at build time and the shared firmware rule on the `Install routes overview` page.
- The ISO build fails because a custom template needs paths absent from the offline store: see the `Offline and discovery images` page for offline coverage and network or cache fallback.

## Limits

- No unattended run is recorded at this revision. The hardware checklist has not been executed, so boot, desktop start and redeployment are unverified.
- The image supports `x86_64-linux` and `aarch64-linux`. Firmware is fixed at ISO build time; shared BIOS/EFI support is on the `Install routes overview` page.
- The configured disk is wiped without an interactive installer.
- The optional home drive is selected at build time; shared modes and LUKS rules are on the `Install routes overview` page.
- The ISO installs the flake snapshot it was built from. Changing the template requires rebuilding the ISO.

Shared install limits are on the `Install routes overview` page; offline coverage and discovery fallback are on the `Offline and discovery images` page.

## Sources

- [Unattended install flow and settings](https://github.com/ojuny-project/ojuny-installer/blob/main/docs/unattended-install.md)
- [ojuny-installer README](https://github.com/ojuny-project/ojuny-installer#readme)
- [make-unattended-iso wrapper](https://github.com/ojuny-project/ojuny-installer/blob/main/scripts/make-unattended-iso.sh)
- [Offline install images](https://github.com/ojuny-project/ojuny-installer/blob/main/docs/offline-install.md)
- [ojuny-template flake module contract](https://github.com/ojuny-project/ojuny-template/blob/main/docs/12-flake-module-contract.md)
