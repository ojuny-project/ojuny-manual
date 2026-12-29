# Minimal installer

> Status: implemented and covered by static, layout, settings and home-drive checks. No hardware install has been completed; the QEMU install and boot script is written but not part of the build.

## What this covers

The reference terminal installer for Ojuny templates. It boots a console-only live ISO, installs an embedded `ojuny-minimal-template` or any template repository that follows the module contract, and writes the machine-specific modules, disk layout, LUKS2 root and optional second `/home` drive from a full-screen TUI. It covers the online and discovery ISOs, building the installer, preflight checks, screen flow, disk layout, engine phases, verification, failures and limits. It does not cover the Calamares desktop installer, offline closures, an unattended product image or a persistent image.

## Before you start

- `x86_64-linux` with Nix and flakes enabled.
- 3.5 GB RAM, a 30 GB target disk and wired network access.
- An 8 GB USB key for the ISO.
- A template URL and optional HTTPS token and branch if you install a fork instead of the embedded template.
- A backup if you use erase mode or reuse a partition destructively. Free-space mode never resizes existing systems.

The RAM minimum covers the installer and the minimal template. A template with large source builds needs more time, not more parallelism: the online ISO caps builds from available RAM so the install runs slowly instead of being OOM-killed. The cap uses the same `MemTotal` tiers as the attended installer; see the `Attended ISO install` page. The same `max-jobs` and `cores` are passed to `nixos-install`.

The embedded template is `ojuny-minimal-template`, which is a small console system with a generated hardware, user and host module. A repository URL replaces the module source, but the account values on the System screen still apply to every install.

## Build the ISO and installer app

From a checkout of the minimal installer repository:

```sh
git clone https://github.com/ojuny-project/ojuny-minimal-installer
cd ojuny-minimal-installer
nix build .#ojuny-minimal-iso              # online live ISO
nix build .#ojuny-minimal-iso-discovery    # LAN cache discovery ISO
nix run .#install                          # installer on an existing NixOS system
nix develop                                # python3, qemu, OVMF, formatters
```

Images land under `result/iso/*.iso`. The repository also exposes `packages.ojuny-minimal-iso-test` and `packages.ojuny-minimal-iso-tui-test` as QEMU fixtures, not product variants. The bootable live image uses `installation-cd-minimal.nix` without a desktop, Calamares, Qt or Plymouth. It disables automatic gettys (`systemd.getty_auto=0`), so the installer owns the console; leaving it starts a root shell. Kernel printk and systemd status output are silenced on the console so nothing draws over the installer.

The discovery ISO runs `nix-cache-discovery` and sends every substitution through the local daemon. Peer discovery and fallback are on the [Offline and discovery images](offline-and-discovery.md) page.

Preflight without installing prints the model, firmware, memory, CPU count, network state, eligible disks and every skipped disk with its reason:

```sh
nix run .#install -- --check
```

## Write and boot

Write the ISO to the USB key with Etcher, Rufus or another image writer run from a temporary shell. Boot the target machine from the key. The installer starts on the console as `systemd.services.ojuny-minimal-install`. On a headless machine, boot with `console=ttyS0`; serial operation follows `/dev/console`. The TUI is keyboard only, uses standard-library curses, and has no mouse or graphical toolkit.

### Keys and controls

| Key | Action |
| --- | --- |
| `up`, `down`, `tab`, `shift-tab` | Move focus between controls and the button bar |
| `left`, `right` | Move between buttons when the button bar has focus |
| `enter` | Edit a text field, open a selection list, toggle a checkbox, or press the focused button |
| `space` | Toggle a checkbox or press the focused button |
| `esc` | Cancel a text edit or close a selection list |
| typing | Filter a selection list with more than 12 entries |
| `q`, `ctrl-c` | Quit to a root shell |

Each form screen ends with `Back`, `Continue` and `Quit`. Continue validates the screen; the first invalid field shows its error and receives focus. While a text field is edited, `ctrl-u` clears it, `home`, `end` and arrows move the caret, and `backspace` and `delete` remove characters. A selection list opens on `enter`; a checkbox toggles with `enter` or `space`. A field that does not apply to the current choice is hidden and skipped by navigation.

### Screens

1. Welcome. Shows machine model, firmware, memory, CPU count, network state and the number of eligible disks. Missing commands or less than 3.5 GiB of RAM stop the installer. No network loops on retry.
2. Template. Fields are `Repository URL`, `Access token` and `Branch`. An empty URL installs the embedded `ojuny-minimal-template`; a URL clones that repository. The token applies only to an HTTP(S) URL and is stored as `~/.git-credentials` with mode `0600`. When a URL is set and `Branch` is empty, the installer lists remote branch names with `other`; selecting a name fills `Branch`, and `other` returns to free text. A failed or empty fetch leaves the field as free text and uses the repository default. An invalid branch is rejected with `git check-ref-format --branch` before anything is written.
3. Git origin. Optional origin URL and token for the installed configuration. Empty means no remote.
4. System. Locale, console keymap, timezone, hostname, username, full name, password and password confirmation. Timezone is chosen from the zone list and filtered by typing. The installed account uses bash; the shell is not selectable.
5. Disk. Firmware, target disk, disk mode (`erase` or `free`), free space, filesystem, home drive, swap, LUKS2 root, passphrase, serial console and final action. The free-space row shows the largest region that fits the 30 GiB minimum.
6. Summary. Read-only recap of every value that reaches the engine, including home mode, selected home device and whether home encryption is used. Encrypted-root homes show whether they use the root passphrase or added the root key. The passphrase is never displayed. Continue asks for final confirmation (`install`, `go back`, `quit`).
7. Progress. Current phase, completed phases, a rolling log tail and a store path counter. The install cannot be cancelled here.
8. Failure. Error, log path and an offer to start a root shell. The target stays mounted for inspection.
9. Finished. Configuration path and install log location, then reboot or power off.

The template source is acquired before any disk write, so a bad URL, token or branch fails without destroying data. Both the embedded template and a repository URL go through the same generation path. If the staged flake exposes `prepare-repo`, the engine runs it with the account, hostname, locale, keymap, timezone and state version instead of writing those modules itself. If it exposes `regenerate-hardware`, hardware generation uses that application. Application fallback and omni-compatibility rules are on the `Flake module contract` page in the `core` module.

### Disk layout

The layout planner works on sectors and is checked against the target region before anything is written.

- Erase mode uses the whole disk from sector 2048 to the last usable sector, excluding the 34 sectors the backup GPT needs.
- Free mode uses the largest unallocated region on the target disk that is at least 30 GiB. It installs alongside existing systems and never resizes them.

The minimal installer applies the shared target-disk filters on the `Install routes overview` page and adds a 30 GiB target or free-region minimum. Existing partitions are eligible in both modes; erase wipes them, and free uses only unallocated space. Free mode can install on a disk that already holds a Windows ESP; the installer always creates its own 4 GiB ESP and never writes next to `EFI/Microsoft`.

| Role | Size | Type | Filesystem |
| --- | --- | --- | --- |
| `bios-boot` | 1 MiB | `EF02` | none |
| `esp` | 4 GiB | `EF00` | vfat, mounted at `/boot` |
| `swap` | none, 4 GiB, or RAM rounded up to GiB | `8200` | swap |
| `root` | remainder, at least 20 GiB | `8300` | ext4, btrfs, xfs or f2fs |

Every partition starts and ends on a 2048-sector boundary. A region that cannot hold the fixed partitions plus a 20 GiB root stops with an error instead of a half-written disk. Filesystems are ext4 (`mkfs.ext4 -F`), btrfs (`mkfs.btrfs -f` with `@`, `@home` and `@nix` subvolumes mounted at `/`, `/home` and `/nix`), xfs (`mkfs.xfs -f`) or f2fs (`mkfs.f2fs -f`).

### Swap, root LUKS and firmware

Swap choices are none, 4 GiB, or RAM rounded up to GiB; the hibernate choice gives a swap partition without resume. Shared swap and BIOS/EFI rules are on the `Install routes overview` page.

LUKS2 wraps the root partition when root encryption is enabled. The root mapper is always `cryptroot`; the passphrase is passed on standard input, never on the command line. UEFI uses systemd-boot with `canTouchEfiVariables` and the ESP mounted at `/boot`. BIOS uses GRUB on the target disk with `useOSProber`; a btrfs root also sets `fsIdentifier = "provided"`.

BIOS with encrypted root uses the shared ESP keyfile rule on the `Install routes overview` page; the bootloader rules also add `boot.initrd.secrets`, `boot.loader.grub.enableCryptodisk` and a key-file line per mapper, and convert the keyslot to PBKDF2 so GRUB can open it. On UEFI, the engine snapshots `efibootmgr` before `nixos-install`, restores the recorded `BootOrder` afterwards, then moves `Linux Boot Manager` above the first internal entry, while BIOS does nothing to the boot order; see the `Recovery` page in the `recovery` module.

If another internal ESP is present, `flake_structure.ensure_multiboot` is called. A template without a multiboot module logs a warning and continues.

### Optional home drive

The home step is separate from the root layout and runs after the root disk is mounted and before hardware generation. It uses the shared `none`, `reformat` and `existing` modes and shared home drive and LUKS rules on the `Install routes overview` page, with these route details:

- `reformat` wipes the selected whole disk with `sgdisk --zap-all`, writes one GPT partition of type `8300` and formats it as ext4, btrfs, xfs or f2fs. When `home_encrypt` is true, the partition is first formatted as LUKS2 and the filesystem is created on `/dev/mapper/crypthome`. With plain root, encryption requires a home passphrase of at least 8 characters.
- `existing` mounts the selected partition read-write with its detected filesystem and never formats it. A detected `crypto_LUKS` partition is opened as `crypthome`; the inner filesystem is detected on the mapper.
- Reformat uses the shared home-drive refusal filters. Existing mode refuses the target disk, ESP, mounted devices and unsupported filesystems.
- The install report records the home mode, disk, partition, inner filesystem, encryption flag, key source (`root`, `home` or `none`), whether the root key was added, mapper, parent LUKS UUID and inner filesystem UUID, never either passphrase. Passphrases are passed on standard input to `cryptsetup` or written only to the temporary key file, and are never logged or reported.

The `Serial console` option adds `console=tty0 console=ttyS0` to the installed system, which starts a getty on ttyS0.

## What the engine writes

The engine runs eight phases and writes a timestamped line to `/tmp/ojuny-install.log`, copied to `~/ojuny-install.log` in the installed system.

1. Checking the target. `disk.validate_target` refuses a missing, mounted, non-block or sub-30-GiB target; `wait_for_network` retries the cache endpoint for two minutes.
2. Preparing the template. The clone or copy happens before anything is written to the target. The embedded source is `/etc/ojuny/flake` (the `ojuny-minimal-template` input). A repository URL is cloned with `--branch` when given and an in-memory credential file when a token is given. The configuration, users and host modules are written from the System and Disk screens, or the template's `prepare-repo` application runs instead; see Screens and the `Flake module contract` page in the `core` module for module names and fallback paths.
3. Partitioning and formatting, using the layout above.
4. Preparing the home filesystem. `home.prepare` reformats or mounts the selected home device under the shared home rules.
5. Generating hardware. `nixos-generate-config --root /mnt`, or the staged flake's `regenerate-hardware` application when present. The result is written as the `system-hardware` and `system-bootloader` modules. LUKS device lines follow the `Setup script install` page in the `install` module; the facter report is written and the host imports module is updated. Generated settings and hardware modules follow the annotations described by the flake contract.
6. Installing the system. `nixos-install --no-root-passwd --root /mnt --flake <staging>#<host>` streamed line by line. The progress screen counts completed phases and displays store activity.
7. Finishing the configuration. The staging tree is copied to the installed flake location from `ojuny.repoPath`; it was already committed to git before `nixos-install`, so the copy keeps that history. The optional origin and credential helper are set, `~/.config/nix-settings-gui/config.json` is written, the home tree is handed to the user, and `~/ojuny-install.log` and `~/install-report.json` are copied. When a template branch is set, the installed repository is renamed with `git branch -M`; with an origin URL it also gets `remote.origin.fetch`, `branch.<name>.remote` and `branch.<name>.merge` for that branch.
8. Unmounting and syncing. `home.unmount` unmounts `/mnt/home` and closes `crypthome` when the home device was encrypted. The recursive unmount removes the rest of the target tree.

## Verify

After the install, the Finished screen shows the configuration path and log location. On the installed system, check the generated files, git history, install log and report:

```sh
ls ~/repos/nix-flake/modules/00-hardware.nix   # or the template's detected hardware module
ls ~/repos/nix-flake/modules/00-host.nix
ls ~/repos/nix-flake/modules/00-user.nix
git -C ~/repos/nix-flake log --oneline
cat ~/install-report.json
ls ~/ojuny-install.log
```

For the desktop template, expected paths follow its module layout under `modules/07-system/` and `modules/01-users/`; another template may place modules according to its contract. The report records the home fields described under Optional home drive without either passphrase. On the installed system, validate the configuration and apply changes with `ojuny`:

```sh
ojuny flake validate
sudo ojuny rebuild boot
```

Use `sudo ojuny rebuild boot` for the next boot or `sudo ojuny rebuild` to switch immediately; see the `Build and rebuild` page in the `cli` module. The installed template provides `ojuny`; before the first rebuild the settings configuration written by the installer points the CLI at the flake.

The repository also ships QEMU test scripts and an attended hardware checklist. `scripts/qemu-test.sh` builds a fixture ISO, installs into a 40 GiB qcow2 disk, then boots the installed disk with OVMF and waits for a login prompt. `HOME_MODE=reformat` or `HOME_MODE=existing` exercises the second-drive step, and `HOME_ENCRYPT=1` encrypts a reformat. `scripts/qemu-tui-test.sh` boots a serial fixture and fails if kernel or systemd output draws over the TUI during a quiet window. The checklist covers each home mode, root and home encryption, BIOS firmware, a template by URL, git history and the report fields. None of the hardware checklist has been run.

## If it fails

- Missing commands or less than 3.5 GiB of RAM stop the installer at the Welcome screen.
- No network loops on retry. Check the wired connection or the discovery cache endpoint.
- A bad template URL, token or branch stops before the disk is written. The token only applies to HTTP(S), and an empty branch uses the repository default.
- The target is missing, mounted, not a block device or smaller than 30 GiB: check the disk and unmount its partitions.
- Free-space mode cannot find a 30 GiB region: the installer stops before writing anything. It never shrinks an existing filesystem; see the `Multiboot` page in the `multiboot` module for NTFS.
- An existing home with several top-level directories and no matching username stops with a named error; see the shared home drive rules on the `Install routes overview` page.
- A failure during install shows the Failure screen with the error, log path and a root shell offer. The target stays mounted so the log and layout can be inspected.
- A BIOS encrypted-root install or unexpected boot passphrase prompt points to the bootloader rules under Swap, root LUKS and firmware.
- If the installed system does not boot, check the selected firmware against the machine and the shared firmware rules on the `Install routes overview` page.

## Limits

- `x86_64-linux` only.
- Two ISOs: online and discovery. There is no offline closure, persistent image or unattended product variant. Test fixtures `nixos/test.nix` and `nixos/tui-test.nix` are not supported images.
- Build parallelism is capped from available memory with the same `MemTotal` tiers as the attended installer; large source builds take a long time on low-memory machines.
- Erase-disk and free-space installs only. The installer never shrinks a filesystem; ESP behavior is described under Disk layout and Windows dual-boot rationale is on the `Multiboot` page in the `multiboot` module.
- There is no LVM, RAID, ZFS or multi-device btrfs for the root layout, and the hibernate choice is not wired to resume.
- Home LUKS uses `crypthome` and follows the shared home LUKS rules; BIOS encrypted-root keyfile behavior is on the `Install routes overview` page.
- No `nixos-hardware` profile detection. A template that ships `system-hardware-quirks` keeps what it ships; the installer does not write one.
- A template URL selects the module source. It does not bring a prepared account or host registration; the System screen values apply to every install and the installer writes the configuration, users, host, hardware, bootloader and imports modules either way.
- Progress is phase based plus a count of store activity lines, not the item-completion counter of the Calamares installer.

Shared home drive, LUKS, BIOS/firmware, target-disk filters, offline coverage and temporary-probe limits are on the `Install routes overview` page.

## Sources

- [ojuny-minimal-installer README](https://github.com/ojuny-project/ojuny-minimal-installer#readme)
- [Screen flow](https://github.com/ojuny-project/ojuny-minimal-installer/blob/main/docs/screen-flow.md)
- [Install engine](https://github.com/ojuny-project/ojuny-minimal-installer/blob/main/docs/install-engine.md)
- [Disk layout](https://github.com/ojuny-project/ojuny-minimal-installer/blob/main/docs/disk-layout.md)
- [Limits](https://github.com/ojuny-project/ojuny-minimal-installer/blob/main/docs/limits.md)
- [Testing](https://github.com/ojuny-project/ojuny-minimal-installer/blob/main/docs/testing.md)
- [ojuny-minimal-template README](https://github.com/ojuny-project/ojuny-minimal-template#readme)
- [ojuny-template flake module contract](https://github.com/ojuny-project/ojuny-template/blob/main/docs/12-flake-module-contract.md)
