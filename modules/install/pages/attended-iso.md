# Attended ISO install

> Status: untested. The attended Calamares ISOs build and the attended image boots in QEMU, but no attended install has been completed in QEMU or on hardware.

## What this covers

Build the attended Calamares ISO, boot it, complete each installer page, choose a template and disk layout, and verify the installed system. It covers the online, discovery and offline attended images, the optional second `/home` drive, root and home LUKS2 encryption, and EFI or BIOS firmware. It does not cover the unattended image, the terminal minimal installer, or the settings you change after first login.

## Before you start

- An `x86_64-linux` or `aarch64-linux` machine with Nix and flakes enabled. An `x86_64-linux` host builds `aarch64-linux` images through QEMU binfmt or a remote `aarch64` builder.
- Network access for the build and for the online and discovery images at install time.
- A target machine with at least 4 GB of RAM and a 30 GB disk. Partitioning is destructive.
- An 8 GB USB key for offline images; size thresholds are on the `Offline and discovery images` page.
- A backup of anything on the target disk.
- For a custom template, a git URL and optionally an HTTPS token and branch.
- A wired network connection for online and discovery installs.

Firmware follows the shared EFI/BIOS rule on the `Install routes overview` page. On `x86_64-linux`, the firmware mode comes from the machine that boots the ISO.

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

The image lands under `result/iso/*.iso`. ISO target naming and size thresholds are on the `Offline and discovery images` page. Build time and image sizes for the online variants are not recorded.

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

Add `-nic none` to test an offline image without network. The attended ISO has been booted with 4 GB RAM and two threads; no install time is measured. On `aarch64-linux` hosts, boot the aarch64 ISO with `qemu-system-aarch64` and AAVMF firmware.

## Installer pages

The page sequence is welcome, template, locale, keyboard, users, git origin, home, partition, summary, install, and finished. The summary is read-only and repeats the account, hostname, bootloader, home drive, disk layout, template and repository.

### Template page

The template page chooses the bundled template or a prepared `ojuny-template` repository. A custom repository is the buddy-link flow: paste a repository link, keep that setup, and write your own user, hostname and hardware into the clone. The clone does not need to arrive pre-configured for this machine.

The URL, optional HTTPS token and optional branch are entered here. An SSH clone uses your key and gets no credential helper. A custom repository must declare a `nixosConfigurations` host so the installer can find it; the host module is usually `modules/07-system/00-host.nix`, but any module following the flake contract works. See the `Flake module contract` page in the `core` module for the module contract and preparation applications. The installer reads the host entry and writes the new account, hostname and hardware into the clone.

Shell setup is template-owned. The installer passes no login shell unless you select one; `ojuny-template` sets zsh by default, while `ojuny-minimal-template` leaves the shell out so NixOS uses bash.

If the template exposes `prepare-repo` or `regenerate-hardware`, the installer runs those applications; preparation fallback and omni-compatibility rules are on the `Flake module contract` page in the `core` module. A clone or git setup failure stops the install with a blocking error. Close and reopen the installer, correct the template or origin page, and retry.

### Users and git origin

The users page creates the primary account and hostname. The password is hashed into the Nix configuration and is never stored as plain text. Default groups in the desktop template are `networkmanager`, `wheel`, `video` and `input`; the installer may also include `users` depending on the template, and the default shell is zsh unless template-owned or selected. SSH public keys can be added on the account page. In a prepared repository, the host registration already exists; the installer writes the new account and hostname into the clone.

The git origin page applies to the bundled template. Leave the URL empty to keep the installed configuration local, or enter an HTTPS or SSH remote. An HTTPS remote with a token writes `~/.git-credentials` with mode `0600`. The initial commit is authored as `Ojuny Installer <installer@ojuny.local>`. A prepared clone keeps its own remote and history, and adds a hardware regeneration commit on top.

### Partition page

The partition page offers erase disk, replace a partition, and install alongside existing systems. Whole-disk erase destroys the selected disk. Alongside mode can shrink XFS, EXT4, BTRFS, f2fs and vfat partitions automatically. The installer cannot resize NTFS; the partition page shows its warning before the disk layout is chosen. Windows shrinking, BitLocker, Windows-first order and ESP rationale are on the `Multiboot` page in the `multiboot` module.

The installer creates a 4 GiB Ojuny ESP in the replaced partition, leaves the Windows ESP unassigned, and rejects using the Windows ESP as the Ojuny boot partition. systemd-boot, rEFInd, the kernels, the initrds and the recovery UKI live on the Ojuny ESP.

The default root filesystem is ext4. btrfs, xfs and f2fs are available. An ESP-mounted `/boot` uses a recommended 4 GiB size. Every install mode (erase, replace, alongside) offers the same swap choice: none, swap without hibernate, or swap with hibernate. LUKS2 encryption is optional and covers the root partition. Shared swap, LUKS2 and firmware rules are on the `Install routes overview` page.

If another internal ESP or operating system would not be visible to systemd-boot, the installer scans internal drives and enables the optional rEFInd "Other systems" helper. The installed system also enables the recovery UKI by default, building a signed recovery image on the Ojuny ESP and adding an `Ojuny Recovery` firmware entry. The Recovery settings page can turn it off.

### Home page

The home page optionally uses a second drive as `/home` with the shared `none`, `reformat` and `existing` modes; shared home drive and LUKS rules are on the `Install routes overview` page. On this route `Encrypt home` wraps a reformatted partition in LUKS2, and an existing `crypto_LUKS` partition is opened with its passphrase.

The page is disabled when the partition page already reuses a `/home` partition. Ownership normalization and refusal filters follow the shared rules on the overview page.

### Install step and resource guard

Installation evaluates and builds the target system with the target root's store, then runs `nixos-install --system <toplevel>` so installation only sets the system and bootloader. Staging files, `TMPDIR`, `XDG_CACHE_HOME` and `XDG_STATE_HOME` stay on the target disk rather than in live RAM. The live ISO store acts as a local substituter for paths already present in the live environment.

Before the build and offline preload, the resource guard checks free space on the target and live filesystems, available memory, and chooses build parallelism from `MemTotal`: one job and one core below 8 GiB, one job and up to two cores below 24 GiB, one job and up to four cores below 48 GiB, then up to two jobs and four cores. The same `max-jobs` and `cores` values apply to the target build and `nixos-install`. During the build it samples every five seconds and aborts on a reserve breach, a low-memory condition, or a genuinely stalled build. The abort writes the reason and the last 40 output lines to `/tmp/ojuny-install.log`.

Progress is item completion, not elapsed time. Calamares counts unique install items and shows build and copy activity with a rotating status line every five seconds. A single long build or large store path can hold the bar at one item until it finishes. The installer writes a timestamped log to `~/ojuny-install.log` on the installed system.

## After the install

Remove the USB key and reboot. Log in with the account from the users page. The configuration is a git repository at the installed flake location from `ojuny.repoPath`, usually `~/repos/nix-flake` unless the template or settings select another clone-relative path; see the `Flake module contract` page in the `core` module. Generated files follow the flake contract, so in the desktop template they are under `modules/07-system/` and `modules/01-users/`; another template can place them elsewhere.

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

On UEFI, the installer saves the firmware boot order before `nixos-install`, restores it afterwards, and inserts `Linux Boot Manager` above the first internal entry; see the `Recovery` page in the `recovery` module for the shared boot-order rule.

To evaluate the flake after first boot, use `ojuny flake validate` or a boot-mode rebuild:

```sh
sudo ojuny rebuild boot
```

Use `sudo ojuny rebuild` to switch the running system immediately. See the `Build and rebuild` page in the `cli` module for rebuild command semantics.

## If it fails

- `could not clone the prepared template repository <url>` means the URL, token or branch is wrong, or the machine has no route to the host. The install stops before any system is written. Reopen the installer, correct the template page and retry.
- `could not read the hostname from the prepared repository` means the repository has no `nixosConfigurations` entry or the expected host declaration. Add the host entry to the fork or use the bundled template.
- `could not finish the git setup` means the origin remote or token failed after the system was installed. The installer stops rather than leaving a half-configured repository. Correct the page and retry, or set the remote by hand after first boot.
- A template preparation application failure stops at the preparation step; preparation fallback rules are on the `Flake module contract` page in the `core` module.
- A resource guard abort terminates the build group and shows an error in Calamares with the reason in `/tmp/ojuny-install.log`. Free space on the target, or reduce the template closure.
- If the live session starts but the installer window does not, reopen it from the `Install Ojuny` entry. If the machine boots to firmware settings instead of the ISO, check the boot order and write the key again.
- If the installed system does not boot, check the firmware mode against the machine and the shared firmware rule on the `Install routes overview` page, and confirm the boot partition layout.

## Limits

- No attended run has been completed at this revision, in QEMU or on hardware. Install time, the exact Calamares screen layout, and the installed system's first boot are not measured.

Shared install rules and limits, including BIOS/firmware, target-disk filters, swap, LUKS2, offline coverage, the second `/home` drive shape, Secure Boot and the temporary `nixos/debug.nix` probe, are on the `Install routes overview` page.

## Sources

- [ojuny-installer README](https://github.com/ojuny-project/ojuny-installer#readme)
- [Attended install tests and flow](https://github.com/ojuny-project/ojuny-installer/blob/main/docs/attended-install.md)
- [Offline install images](https://github.com/ojuny-project/ojuny-installer/blob/main/docs/offline-install.md)
- [ojuny-template flake module contract](https://github.com/ojuny-project/ojuny-template/blob/main/docs/12-flake-module-contract.md)
- [ojuny-cli rebuild reference](https://github.com/ojuny-project/ojuny-cli/blob/main/docs/cli-reference.md)
