# Attended ISO install

> Status: untested. The attended Calamares ISOs build and the attended image boots in QEMU, but no attended install has been completed in QEMU or on hardware.

## What this covers

Build the attended Calamares ISO, boot it, complete each installer page, choose a template and disk layout, and verify the installed system. It covers the online, discovery and offline attended images, the optional second `/home` drive, root and home LUKS2 encryption, and EFI or BIOS firmware. It does not cover the unattended image, the terminal minimal installer, or the settings you change after first login.

## Before you start

- An `x86_64-linux` or `aarch64-linux` machine with Nix and flakes enabled. An `x86_64-linux` host builds `aarch64-linux` images through QEMU binfmt or a remote `aarch64` builder.
- Network access for the build and for the online and discovery images at install time.
- A target machine with at least 4 GB of RAM and a 30 GB disk. Partitioning is destructive.
- An 8 GB USB key. Offline images are checked against 8,000,000,000 bytes.
- A backup of anything on the target disk.
- For a custom template, a git URL and optionally an HTTPS token and branch.
- A wired network connection for online and discovery installs. The installer has no Wi-Fi configuration step.

The installer supports EFI with systemd-boot and BIOS with GRUB on `x86_64-linux`. An `aarch64-linux` image is UEFI-only and uses systemd-boot. On `x86_64-linux`, the firmware mode comes from the machine that boots the ISO.

## Build the ISO

Clone the installer and build an attended image:

```sh
git clone https://github.com/ojuny-project/ojuny-installer
cd ojuny-installer
nix build .#ojuny-iso                 # attended, online
nix build .#ojuny-iso-discovery       # attended, LAN cache discovery
nix build .#ojuny-iso-offline         # attended, full system offline
```

The short package names resolve for the host system. To be explicit, or to build the other architecture:

```sh
nix build .#packages.x86_64-linux.ojuny-iso
nix build .#packages.x86_64-linux.ojuny-iso-discovery
nix build .#packages.x86_64-linux.ojuny-iso-offline
nix build .#packages.aarch64-linux.ojuny-iso
nix build .#packages.aarch64-linux.ojuny-iso-discovery
nix build .#packages.aarch64-linux.ojuny-iso-offline
```

The image lands under `result/iso/*.iso`. The six ISO targets are separate per-architecture images, not a combined multi-architecture image. `aarch64-linux` artifact base names include `-aarch64-linux` and the output file name includes `-aarch64`; the `x86_64-linux` output names stay unchanged. Build time and image sizes for the online variants are not recorded.

Choose the offline image when the target has no wired connection. The offline image carries the full default system closure and the template's locked flake inputs. See [Offline and discovery images](offline-and-discovery.md) for its contents, size checks and network boundaries.

## Write and boot

Write the ISO to the USB key with Etcher or Rufus. If a writer is not installed, run one from a temporary shell with `nix shell` instead of adding it to the system.

Boot the target machine from the key. The live session starts the installer as a desktop application. The installer can be closed without writing anything and reopened from the `Install Ojuny` entry in the application menu.

To test in QEMU, the attended image needs `virtio-vga-gl` with `gl=on`; plain VGA, QXL and 2D `virtio-vga` render the Wayland session incorrectly. For example, on `x86_64-linux`:

```sh
qemu-img create -f qcow2 /tmp/ojuny-test.qcow2 20G
firmware="$(nix build --no-link --print-out-paths nixpkgs#OVMF.fd)/FV/OVMF.fd"
iso="$(echo result/iso/*.iso)"

qemu-system-x86_64 \
  -enable-kvm -m 4096 -smp 4 -cpu host \
  -bios "$firmware" \
  -device virtio-vga-gl \
  -device virtio-keyboard-pci -device virtio-tablet-pci \
  -drive file="$iso",media=cdrom,readonly=on \
  -drive file=/tmp/ojuny-test.qcow2,if=virtio \
  -netdev user,id=net0 -device virtio-net-pci,netdev=net0 \
  -display gtk,gl=on
```

Add `-nic none` to test an offline image without network. The attended ISO has been booted with 4 GB RAM and two threads; no install time is measured. On `aarch64-linux` hosts, boot the aarch64 ISO with `qemu-system-aarch64` and AAVMF firmware; the ISO is UEFI-only.

## Installer pages

The page sequence is welcome, template, locale, keyboard, users, git origin, home, partition, summary, install, and finished. The summary is read-only and repeats the account, hostname, bootloader, home drive, disk layout, template and repository.

### Template page

The template page chooses the bundled template or a prepared `ojuny-template` repository. A custom repository is the buddy-link flow: paste a repository link, keep that setup, and write your own user, hostname and hardware into the clone. The clone does not need to arrive pre-configured for this machine.

The URL, optional HTTPS token and optional branch are entered here. An SSH clone uses your key and gets no credential helper. A custom repository must declare a `nixosConfigurations` host so the installer can find it; the host module is usually `modules/07-system/00-host.nix`, but any module following the flake contract works. The installer reads the host entry and writes the new account, hostname and hardware into the clone.

Shell setup is template-owned. The installer passes no login shell unless you select one; `ojuny-template` sets zsh by default, while `ojuny-minimal-template` leaves the shell out so NixOS uses bash.

If the template exposes `prepare-repo` or `regenerate-hardware`, the installer runs those applications. A template with another shape needs its own applications or a matching ISO; omni-compatibility is not guaranteed. A clone or git setup failure stops the install with a blocking error. Close and reopen the installer, correct the template or origin page, and retry.

### Users and git origin

The users page creates the primary account and hostname. The password is hashed into the Nix configuration and is never stored as plain text. Default groups in the desktop template are `networkmanager`, `wheel`, `video` and `input`; the installer may also include `users` depending on the template, and the default shell is zsh unless template-owned or selected. SSH public keys can be added on the account page. In a prepared repository, the host registration already exists; the installer writes the new account and hostname into the clone.

The git origin page applies to the bundled template. Leave the URL empty to keep the installed configuration local, or enter an HTTPS or SSH remote. An HTTPS remote with a token writes `~/.git-credentials` with mode `0600`. The initial commit is authored as `Ojuny Installer <installer@ojuny.local>`. A prepared clone keeps its own remote and history, and adds a hardware regeneration commit on top.

### Partition page

The partition page offers erase disk, replace a partition, and install alongside existing systems. Whole-disk erase destroys the selected disk. Alongside mode can shrink XFS, EXT4, BTRFS, f2fs and vfat partitions automatically. Ojuny does not resize NTFS, and the live ISO has neither `ntfs-3g` nor `ntfsresize`, so the installer cannot offer NTFS resizing. Shrink a Windows partition in Windows Disk Management before starting, and export the BitLocker recovery key first when BitLocker is enabled. The partition page shows this warning before the disk layout is chosen.

Install Windows first. Windows recreates the EFI system partition when it installs, so a Linux bootloader installed before Windows is removed. Do not resize the 200 MiB Windows ESP. The installer creates a 4 GiB Ojuny ESP in the replaced partition and leaves the Windows ESP unassigned. It rejects using the Windows ESP as the Ojuny boot partition. systemd-boot, rEFInd, the kernels, the initrds and the recovery UKI live on the Ojuny ESP.

The default root filesystem is ext4. btrfs, xfs and f2fs are available. An ESP-mounted `/boot` uses a recommended 4 GiB size. Every install mode (erase, replace, alongside) offers the same swap choice: none, swap without hibernate, or swap with hibernate. LUKS2 encryption is optional and covers the root partition.

On `x86_64-linux`, BIOS installs use GRUB with a generated keyfile for encrypted boot. UEFI installs use systemd-boot. On `aarch64-linux`, only UEFI and systemd-boot are available.

If another internal ESP or operating system would not be visible to systemd-boot, the installer scans internal drives and enables the optional rEFInd "Other systems" helper. The installed system also enables the recovery UKI by default, building a signed recovery image on the Ojuny ESP and adding an `Ojuny Recovery` firmware entry. The Recovery settings page can turn it off.

### Home page

The home page optionally uses a second drive as `/home`:

- `none` keeps `/home` on the root filesystem. This is the default.
- `reformat` destroys the selected whole disk, writes one GPT partition and formats it as ext4, btrfs, xfs or f2fs. `Encrypt home` optionally wraps that partition in LUKS2.
- `existing` mounts an existing ext4, btrfs, xfs or f2fs partition without formatting it, or opens an existing `crypto_LUKS` partition with its passphrase.

For a reformatted home with plain root, encryption requires a home passphrase. With encrypted root, the home drive reuses the root passphrase so one key unlocks both. With an existing LUKS home and encrypted root, the entered passphrase opens the partition; if it differs from the root passphrase, the installer adds the root passphrase as a second key using a temporary mode-0600 key file that is deleted immediately. The boot passphrase is prompted by initrd; no persistent keyfile is written.

The installer mounts the home drive before hardware generation, so the generated hardware module records `fileSystems."/home"`. It renames a single existing top-level user directory to the primary account and recursively sets ownership to `1000:100`. vfat and NTFS home partitions are rejected because they cannot carry POSIX ownership. The page is disabled when the partition page already reuses a `/home` partition, and using the target disk, live medium, mounted devices, removable or USB media, or the ESP as the home drive is refused.

### Install step and resource guard

Installation evaluates and builds the target system with the target root's store, then runs `nixos-install --system <toplevel>` so installation only sets the system and bootloader. Staging files, `TMPDIR`, `XDG_CACHE_HOME` and `XDG_STATE_HOME` stay on the target disk rather than in live RAM. The live ISO store acts as a local substituter for paths already present in the live environment.

Before the build and offline preload, the resource guard checks free space on the target and live filesystems, available memory, and chooses build parallelism from `MemTotal`: one job and one core below 8 GiB, one job and up to two cores below 24 GiB, one job and up to four cores below 48 GiB, then up to two jobs and four cores. The same `max-jobs` and `cores` values apply to the target build and `nixos-install`. During the build it samples every five seconds and aborts on a reserve breach, a low-memory condition, or a genuinely stalled build. The abort writes the reason and the last 40 output lines to `/tmp/ojuny-install.log`.

Progress is item completion, not elapsed time. Calamares counts unique install items and shows build and copy activity with a rotating status line every five seconds. A single long build or large store path can hold the bar at one item until it finishes. The installer writes a timestamped log to `~/ojuny-install.log` on the installed system.

## After the install

Remove the USB key and reboot. Log in with the account from the users page. The configuration is a git repository at `~/repos/nix-flake` (or the clone-relative path selected by the template). Generated files follow the template module contract, so in the desktop template they are under `modules/07-system/` and `modules/01-users/`; another template can place them elsewhere.

Verify the generated files and repository:

```sh
ls ~/repos/nix-flake/modules/07-system/00-hardware.nix
ls ~/repos/nix-flake/modules/07-system/00-host.nix
ls ~/repos/nix-flake/modules/07-system/facter.json
ls ~/repos/nix-flake/modules/01-users/01-user.nix
git -C ~/repos/nix-flake log --oneline
git -C ~/repos/nix-flake remote -v
ls ~/ojuny-install.log
```

Expected: the generated modules exist, the host is registered, a bundled install has one commit, and a prepared install keeps the fork history plus a hardware regeneration commit. A remote appears only if you entered an origin, and a prepared clone keeps its own remote. The repository does not record a full attended run, so treat these checks as the expected shape rather than a verified transcript.

On UEFI, the installer restores the firmware boot order captured before `nixos-install`, then inserts `Linux Boot Manager` above the first internal entry. This cancels the one-time move to the top done by `bootctl install`, so external entries keep their positions.

To evaluate the flake after first boot, use `ojuny flake validate` or a boot-mode rebuild:

```sh
sudo ojuny rebuild boot
```

`sudo ojuny rebuild boot` builds the configuration and makes the new generation the boot default. Use `sudo ojuny rebuild` to switch the running system immediately.

## If it fails

- `could not clone the prepared template repository <url>` means the URL, token or branch is wrong, or the machine has no route to the host. The install stops before any system is written. Reopen the installer, correct the template page and retry.
- `could not read the hostname from the prepared repository` means the repository has no `nixosConfigurations` entry or the expected host declaration. Add the host entry to the fork or use the bundled template.
- `could not finish the git setup` means the origin remote or token failed after the system was installed. The installer stops rather than leaving a half-configured repository. Correct the page and retry, or set the remote by hand after first boot.
- A template preparation application failure stops at the preparation step. A custom template without the expected host, user or hardware modules needs its own `prepare-repo` and `regenerate-hardware` applications.
- A resource guard abort terminates the build group and shows an error in Calamares with the reason in `/tmp/ojuny-install.log`. Free space on the target, or reduce the template closure.
- If the live session starts but the installer window does not, reopen it from the `Install Ojuny` entry. If the machine boots to firmware settings instead of the ISO, check the boot order and write the key again.
- If the installed system does not boot, check the firmware mode against the machine and confirm the boot partition layout. An EFI image on a BIOS-only machine, or the reverse, cannot boot.

## Limits

- No attended run has been completed at this revision, in QEMU or on hardware. Install time, the exact Calamares screen layout, and the installed system's first boot are not measured.
- BIOS is supported only on `x86_64-linux`. `aarch64-linux` is UEFI-only.
- The online and discovery images need network access at install time. The offline image covers the default full system; unusual hardware modules, out-of-tree drivers, optional patches and custom template paths absent from the live store can still need network or a cache.
- There is no Wi-Fi configuration step in the installer. Use a wired connection for an online or discovery install.
- Secure Boot is not enabled by the installer. It is an optional post-install step on UEFI systems that already boot with systemd-boot.
- NTFS is never resized. XFS, EXT4, BTRFS, f2fs and vfat can be shrunk in alongside mode.
- A second `/home` drive is a single whole disk or a single existing partition. There is no home RAID, LVM, ZFS or multi-device btrfs. vfat and NTFS home partitions are rejected.
- LUKS2 is offered for the root partition and the optional home drive; the attended sources do not describe swap encryption.
- The live, discovery and offline ISOs import `nixos/debug.nix`, a temporary SSH and troubleshooting probe. It is documented to be removed before release.

## Sources

- [ojuny-installer README](https://github.com/ojuny-project/ojuny-installer#readme)
- [Attended install tests and flow](https://github.com/ojuny-project/ojuny-installer/blob/main/docs/attended-install.md)
- [Offline install images](https://github.com/ojuny-project/ojuny-installer/blob/main/docs/offline-install.md)
- [ojuny-template flake module contract](https://github.com/ojuny-project/ojuny-template/blob/main/docs/12-flake-module-contract.md)
- [ojuny-cli rebuild reference](https://github.com/ojuny-project/ojuny-cli/blob/main/docs/cli-reference.md)
