# Storage and mounts

> Status: implemented in the template, installer and CLI sources; described from source and docs. No live mount, home-drive setup or encryption unlock is recorded for this manual page.

## What this covers

The Mounts page and its mount editor, internal data mounts, external media automounting and write-cache behavior, filesystem maintenance, installer second `/home` drives, swap, LUKS2 encryption, the `ojuny disk` commands, and the Home Server storage variant. It does not cover partitioning a new install or bootloader setup.

## Core filesystems and the Mounts page

Core filesystems and swap from the installer belong in the generated hardware module. That file has no `@menu` header, so it never appears in the settings window. Additional internal data disks, partitions, tmpfs, and bind mounts belong on the **Mounts** page in category `07-System` with order 75 (`modules/07-system/10-mounts.nix`). The Console template has the same page at `modules/05-system/09-mounts.nix`.

The page's **Additional mounts** control uses the `mounts` widget on a mountpoint-keyed `fileSystems` attribute set. The generated Nix uses UUIDs. The table shows mount location, drive name, drive UUID, and options, with Edit and Remove actions, plus Migrate when the target is non-empty and user-owned. The add row lists non-mounted partitions only and provides a mount location field, Add mount, Automount all, Add tmpfs, and Add bind mount.

A modal is required when the filesystem needs an owner mapping, a driver, a subvolume, a size, or a mode; Cancel prevents the row from being added. The owner mapping uses three dropdowns for owner, group, and everyone else. **Unpartitioned drives** shows internal disks and unformatted partitions with one Modify button: a disk opens `cfdisk`, and a partition opens the filesystem chooser. A partition that already has a filesystem is refused before formatting. Saves rewrite the whole literal while preserving fields the widget does not model.

The widget refuses a mountpoint that is relative, duplicated, or resolves under `/`, `/nix`, `/boot`, `/efi`, `/bin`, `/lib`, `/var`, or `/etc`.

## External media

The external media group in the same module controls:

| Control | Option | Default |
| --- | --- | --- |
| Mount removable media automatically | `services.devmon.enable` | on |
| Disk service | `services.udisks2.enable` | on |
| File browser integration | `services.gvfs.enable` | on |
| Synchronous writes on removable media | `ojuny.mounts.syncWrites` | on |
| Disable write cache on external drives | `ojuny.mounts.disableWriteCache` | on |
| Mount removable media without a password | `ojuny.mounts.passwordless` | on |

`devmon` runs for users other than `greeter`. `udisks2` performs mount, unmount, and filesystem operations; `gvfs` exposes removable media and network locations to file browsers. The passwordless switch adds a polkit rule allowing active local sessions to mount through `udisks2`. The module also adds exFAT, NTFS, and f2fs support and installs filesystem tools including `btrfs-progs`, `cryptsetup`, `dosfstools`, `e2fsprogs`, `exfatprogs`, `f2fs-tools`, `hdparm`, `ntfs3g`, `rsync`, `util-linux`, and `xfsprogs`.

### Write-cache guarantees

A copy to a USB drive is not guaranteed safe to unplug without `sync` or unmount because two caches can hold data after `write(2)` returns: the kernel page cache and the drive's volatile write cache. `sync` and unmount flush both.

The two switches are independent:

- **Synchronous writes on removable media** sets `sync` in the udisks mount options for USB filesystems through a udev override. Every mount through udisks, including devmon, gvfs, and `udisksctl mount`, passes the option. A copy that returns from `write(2)` has been written and acknowledged by the device.
- **Disable write cache on external drives** runs `hdparm -q -W0` on each USB disk at hotplug, so the drive acknowledges a write only after data is on the medium.

With both switches on, a copy to a USB filesystem that returns from `write(2)` is on the medium, and the device can be unplugged without running `sync`. Turning off the first restores asynchronous mounts; turning off the second keeps the drive cache; turning off both restores stock behavior and the manual `sync` requirement.

To check a mounted device:

```sh
findmnt -no FSTYPE,OPTIONS /run/media/$USER/LABEL
hdparm -W /dev/sdX
```

The mount options contain `sync`; `hdparm -W` reports write-caching off when the drive accepted the command. Unmount or eject remains the recommended removal path because it flushes, releases the mount, and powers the device down cleanly.

### Maintenance

- **Periodic TRIM** (`services.fstrim.enable`) is on by default and runs `fstrim` on a timer. A per-mount `discard` option is the alternative.
- **btrfs scrub** (`services.btrfs.autoScrub.enable`) is off by default.

## Home drives, swap, and encryption

The attended and unattended installers can place `/home` on a second drive. The default is `none`, keeping `/home` on the root filesystem.

- **reformat**: destroys the selected whole disk, writes one GPT partition, and formats it as ext4, btrfs, xfs, or f2fs. `Encrypt home` optionally wraps that partition in LUKS2.
- **existing**: mounts an existing ext4, btrfs, xfs, or f2fs partition without formatting it, or opens an existing `crypto_LUKS` partition with its passphrase.

For a reformatted home with plain root, encryption requires a home passphrase. With an encrypted root, the home drive reuses the root passphrase so one key unlocks both. With an existing LUKS home and encrypted root, the entered passphrase opens the partition; when it differs from the root passphrase, the installer adds the root passphrase as a second key using a temporary mode-`0600` key file that is deleted immediately. No persistent keyfile is written, and the boot passphrase is prompted by initrd.

The installer mounts the home drive before hardware generation, so the generated hardware module records `fileSystems."/home"`. It renames a single existing top-level user directory to the primary account and recursively sets ownership to `1000:100`. vfat and NTFS home partitions are rejected because they cannot carry POSIX ownership. The home page is disabled when the partition page already reuses a `/home` partition, and using the target disk, live medium, mounted devices, removable or USB media, or the ESP as the home drive is refused.

The attended installer supports EFI with systemd-boot and BIOS with GRUB on `x86_64-linux`; an `aarch64-linux` image is UEFI-only. Every install mode offers the same swap choice: none, swap without hibernate, or swap with hibernate. The unattended wrapper exposes `--swap-size` with default `0` (disabled). LUKS2 root encryption is optional in attended installs and via `--encrypt` in unattended installs (with `--encryption-passphrase`). On `x86_64-linux`, BIOS installs use GRUB with a generated keyfile for encrypted boot; UEFI uses systemd-boot.

The hardware generator also writes one `boot.initrd.luks.devices."<mapper>".device` line per open LUKS device using the encrypted parent partition's UUID rather than the filesystem UUID inside the mapper. This includes encrypted swap so stage 1 can unlock it. Lines already present in the generated hardware config are not duplicated.

Separately, the System settings page exposes `boot.zswap.enable`, off by default. When enabled, zswap uses `zstd`, the shrinker is on, the accept threshold is 90 percent, and the pool size defaults to 25 percent of RAM. Transparent huge pages default to `madvise`.

The Console template's auto-login logs the account in without the greeter but does not unlock a LUKS volume; the disk password or key file is still required at boot.

## Runtime disk commands and disk images

`ojuny disk` wraps `udisksctl` for removable storage. It changes only the running system:

```sh
ojuny disk list
ojuny disk mount <device>
ojuny disk unmount <device>
ojuny disk eject <device>
```

`ojuny disk eject` powers the device off through `udisksctl` and is marked destructive in the command catalog, so check the device path before running it. `ojuny disk list` uses `lsblk`. `ojuny status` also prints disk usage for `/`.

`ojuny-mount-image` opens disk images read-only: it attaches the image, waits for partition nodes, and mounts the first ISO9660 or UDF filesystem before falling back to another filesystem. A hybrid image with an EFI partition therefore opens its ISO root, not the EFI partition. If no partition node appears, it falls back to the read-only disk image mounter. The mount opens in the file manager or reports through a notification.

## Windows and dual-boot notes

Windows NTFS is never resized by Ojuny. Shrink the Windows partition in Windows Disk Management before starting the installer, and export the BitLocker recovery key first when BitLocker is enabled. A forced Linux-side NTFS shrink can leave Windows unbootable. The attended installer can shrink XFS, EXT4, BTRFS, f2fs, and vfat partitions in alongside mode, not NTFS. Install Windows first; Windows recreates the ESP when it installs. Do not resize the 200 MiB Windows ESP. The installer creates a 4 GiB Ojuny ESP in the replaced partition and leaves the Windows ESP unassigned. The whole-disk and unattended paths wipe the disk and are not dual-boot paths.

## Home Server storage variant

The Home Server Mounts page reuses the `mounts` widget for data disks and network locations, while core filesystems stay in the generated hardware module. It also controls periodic `fstrim`, btrfs scrub, and SMART monitoring. There is no RAID or ZFS pool management; data disks are mounted directly.

The server template also has NFS and SMB share controls. NFS has enable, firewall, and an export table with path, clients, and options; port 2049 opens when NFS and its firewall switch are enabled. SMB has enable, firewall, and a share table with name, path, users, and read-only; users become Samba's `valid users` list, root is always invalid, and share paths are created by `systemd.tmpfiles`. NixOS does not create Samba passwords declaratively; set one per user once:

```sh
sudo smbpasswd -a <user>
```

PostgreSQL and MariaDB database lists are managed on the Databases page; the engines stay running and their ports are not opened by the firewall, with native services using local sockets.

## Limits

- The sync mount option waits for device acknowledgement, not commit. Only a drive whose write cache was disabled gives the media guarantee. Devices that reject the ATA write-cache command keep their volatile cache: `hdparm -q -W0` fails quietly, the mount stays synchronous, and data can still be lost from the device cache on a yank.
- Filesystems mounted from `/etc/fstab` are excluded from udisks mount option overrides; the switches apply to dynamic udisks mounts used by devmon, gvfs, and `udisksctl`. Optical drives and internal drives are not matched. Mounts through a setuid `udevil` bypass udisks, though NixOS does not make `udevil` setuid.
- A second `/home` drive is a single whole disk or a single existing partition. There is no home RAID, LVM, ZFS, or multi-device btrfs. vfat and NTFS home partitions are rejected. LUKS2 is offered for root and the optional home drive; the installer pages do not describe a separate swap encryption option.
- The mounts widget refuses relative, duplicate, and reserved-path mountpoints and does not model every possible mount field; unknown fields are preserved but not shown.
- Home Server has no RAID or ZFS pool management, and Samba passwords are imperative.
- No live mount, removable-media copy, home-drive install, or LUKS unlock is recorded for this manual page.

## Sources

- [Template Mounts page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/07-system/10-mounts.nix)
- [External media guarantees and limits](https://github.com/ojuny-project/ojuny-template/blob/main/docs/13-external-media.md)
- [Template host setup and LUKS devices](https://github.com/ojuny-project/ojuny-template/blob/main/docs/03-host-setup.md)
- [Template flake module contract and home drive](https://github.com/ojuny-project/ojuny-template/blob/main/docs/12-flake-module-contract.md)
- [Template configuration page and zswap](https://github.com/ojuny-project/ojuny-template/blob/main/modules/07-system/01-configuration.nix)
- [nix-settings-gui mounts widget](https://github.com/ojuny-project/nix-settings-gui/blob/main/docs/comment-syntax.md)
- [Attended install home page](https://github.com/ojuny-project/ojuny-installer/blob/main/docs/attended-install.md)
- [Unattended install storage options](https://github.com/ojuny-project/ojuny-installer/blob/main/docs/unattended-install.md)
- [Console template storage page](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/05-system/09-mounts.nix)
- [Home Server storage docs](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/docs/storage.md)
- [ojuny CLI reference](https://github.com/ojuny-project/ojuny-cli/blob/main/docs/cli-reference.md)
- [ojuny CLI disk handlers](https://github.com/ojuny-project/ojuny-cli/tree/main/src/ojuny-cli/lib/subtrees)
- [Multiboot and Windows notes](https://github.com/ojuny-project/ojuny-manual/blob/main/modules/multiboot/pages/multiboot.md)
