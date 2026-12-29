# Multiboot

> Status: unverified in this manual. The optional rEFInd helper is off by default and is described from the template module and shell scripts. No end-to-end multiboot boot is recorded in the repository documentation.

## What this covers

How the optional rEFInd helper is enabled, what it installs, how it scans internal drives, how it behaves with Windows and BitLocker, and how Secure Boot signing and limits apply. It does not describe BIOS multiboot or external-drive booting.

## When the helper is needed

systemd-boot reads boot entries from its own ESP and its XBOOTLDR partition. It does not read another ESP. Windows on the same ESP is detected natively. Any other operating system on another ESP or another internal disk needs the helper.

When enabled, systemd-boot gets one extra entry named "Other systems". The entry starts rEFInd, which scans the internal drives and shows the other operating systems it finds. rEFInd always waits for a selection, and its menu includes a Back to Ojuny entry that returns to the systemd-boot menu.

The helper is not installed when the option is off. The attended installer enables it when it finds another internal system that systemd-boot cannot see on its own. In the separate ojuny ESP layout, Windows is on the Windows ESP and the helper is required.

## Enable and disable

The setting is on the Secure Boot page, in the Boot entries group, labelled "Other systems":

```nix
ojuny.multiboot.enable = true;
```

Turning it off removes the rEFInd directory and the "Other systems" entry at the next boot. A cleanup service also removes the helper path from the `sbctl` file database. The service runs only on EFI systems when the boot partition is mounted.

## What it installs

The backend writes these files to the active boot partition, which is the XBOOTLDR partition when one is configured and the ESP otherwise:

- `EFI/ojuny/multiboot/refind_x64.efi`
- `EFI/ojuny/multiboot/refind.conf`
- `EFI/ojuny/multiboot/ojuny-generated.conf`
- `EFI/ojuny/multiboot/icons`, `fonts` and `images`
- `loader/entries/ojuny-other-systems.conf`

The systemd-boot entry is:

```text
title Other systems
efi /EFI/ojuny/multiboot/refind_x64.efi
sort-key o_other_systems
```

`refind.conf` is created only when it does not exist, so its timeout and theme can be edited. Its initial content is:

```text
timeout 0
use_nvram false
scanfor internal,manual,firmware
include ojuny-generated.conf
```

The service rewrites `ojuny-generated.conf` on every scan. That file sets `timeout 0`; rEFInd scans every internal ESP and firmware entry. The ojuny systemd-boot entry acts as the back button to the previous menu.

## Scanning and status

The service runs once at boot after `local-fs.target` on EFI systems with the boot partition mounted. It scans internal, non-removable, non-USB disks. It skips the ojuny ESP and boot devices, then looks for:

- Windows `EFI/Microsoft/Boot/bootmgfw.efi`. It also creates a `Windows Boot Manager` firmware entry when one is missing and `efi.canTouchEfiVariables` is true, keeping the existing boot order with ojuny first.
- Linux EFI loaders `EFI/*/grubx64.efi`, `EFI/*/shimx64.efi` and `EFI/systemd/systemd-bootx64.efi`.
- Unified Kernel Images under `EFI/Linux/*.efi`.
- systemd-boot loader entries under `loader/entries/*.conf`.

The result is written to `/var/lib/ojuny/multiboot.json`. The manifest records the helper path and state, Secure Boot state, BitLocker detection, boot and ESP mount points, partition UUIDs, timestamp, and the detected systems with kind, disk, partition, label and path.

Check the last scan:

```console
$ ojuny multiboot status
```

The status output shows the helper state as `signed`, `unsigned` or `not-required`, the scan time, Secure Boot and BitLocker state, the boot partition, and the detected systems. It reads `/var/lib/ojuny/multiboot.json`. If the manifest is unreadable it reports that the helper is not enabled or has not scanned yet; an invalid manifest exits 5 and suggests a rescan. When the manifest lists no systems but the firmware has a Windows Boot Manager entry, it prints a rescan hint.

A rescan needs root and starts `ojuny-multiboot.service`:

```console
$ sudo ojuny multiboot rescan
```

If the service unit is not present, the command reports that the helper is not enabled and suggests setting `ojuny.multiboot.enable = true` and rebuilding.

Detection runs once at boot. After adding an internal drive:

1. Boot ojuny once so the service scans the new drive.
2. Reboot and select "Other systems".
3. If needed, run `sudo ojuny multiboot rescan` and check `ojuny multiboot status`.

## Windows and BitLocker

rEFInd lists the Windows Boot Manager firmware entry and the Windows ESP loaders. Use the firmware `Windows Boot Manager` entry for BitLocker Windows: rEFInd sets `BootNext` and reboots, so the firmware starts Windows directly and the BitLocker PCR values stay on the expected path. This costs one visible reboot.

The direct chainload of `bootmgfw.efi` or the `BOOTX64.EFI` fallback shows the BitLocker password prompt and then fails to load Windows, so it is not the supported path. The scan records BitLocker detection in the manifest so `ojuny multiboot status` can show it. The service creates the Windows Boot Manager NVRAM entry if it is missing and keeps the existing boot order, so ojuny stays first.

Under Secure Boot the helper can start Windows because Windows Boot Manager is Microsoft signed and enrollment includes the Microsoft keys. Another Linux distribution starts only when its boot loader is signed by a key the firmware trusts.

## Installing alongside Windows

Windows NTFS is never resized by ojuny. Shrink the Windows partition in Windows Disk Management before starting the installer, and export the BitLocker recovery key first when BitLocker is enabled. A forced Linux-side NTFS shrink can leave Windows unbootable.

The attended installer can shrink XFS, EXT4, BTRFS, f2fs and vfat partitions and install into the freed space. It does not resize NTFS. The whole-disk and unattended paths wipe the disk and are not dual-boot paths.

Install Windows first. Windows recreates the ESP when it installs and removes a Linux bootloader installed before it. Windows keeps its 200 MiB ESP, 16 MiB MSR, Windows partition and 750 MiB recovery partition. Do not resize the 200 MiB Windows ESP. The installer creates the 4 GiB ojuny ESP in the replaced partition, whether that is free space or an existing partition, leaves the Windows ESP unassigned, and rejects using the Windows ESP as the ojuny boot partition. systemd-boot, rEFInd, the kernels, the initrds and the recovery UKI live on the ojuny ESP. Kernel and initrd files are deduplicated and unused files are removed when old entries are pruned.

In this layout, Windows updates can rebuild the Windows ESP without removing the ojuny bootloader or the recovery UKI. rEFInd is the "Other systems" route to the Windows ESP, and BitLocker Windows starts through the firmware `BootNext` entry.

## Secure Boot

Under Secure Boot the helper must be signed. The service signs it with `sbctl` when the Lanzaboote keys exist under `boot.lanzaboote.pkiBundle` (default `/var/lib/sbctl`). If Secure Boot is on and the helper is not signed, the firmware refuses to start it. `ojuny multiboot status` reports the helper state as `signed`, `unsigned` or `not-required`. Key enrollment and its limits belong to the `Secure Boot` page in the `secure-boot` module.

Adding rEFInd to the measured systemd-boot path changes the PCR 4 measurements. Systems with Lanzaboote measured boot enabled must re-enroll their policy after enabling the helper.

## Limits

- UEFI only. rEFInd does not run on BIOS installs. BIOS uses GRUB with os-prober.
- Two menus are involved: systemd-boot shows "Other systems" and rEFInd shows the targets.
- The helper only sees EFI loaders. A Linux installation whose boot loader is not on an ESP is not listed unless rEFInd has a filesystem driver for it.
- External and optical drives are not scanned.
- Scanning is done at boot, not on hotplug. A new drive needs a boot or a rescan.
- BitLocker Windows requires the firmware Windows Boot Manager path and a visible reboot.
- NTFS is never resized, and the helper does not make the installers shrink NTFS.
- The attended installer and the helper are not recorded as tested end to end on hardware in the repository docs.

## Sources

- [Multiboot design](https://github.com/ojuny-project/ojuny-template/blob/main/docs/09-multiboot.md)
- [Multiboot backend and bootorder service](https://github.com/ojuny-project/ojuny-template/blob/main/modules/backend/01-system/11-boot.nix)
- [Multiboot helper script](https://github.com/ojuny-project/ojuny-template/blob/main/modules/backend/01-system/multiboot.sh)
- [Multiboot cleanup script](https://github.com/ojuny-project/ojuny-template/blob/main/modules/backend/01-system/multiboot-cleanup.sh)
- [ojuny CLI multiboot commands](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-cli/lib/subtrees/multiboot.sh)
- [Installer attended install notes](https://github.com/ojuny-project/ojuny-installer/blob/main/docs/attended-install.md)
