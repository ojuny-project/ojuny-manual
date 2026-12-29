# Recovery

> Status: unverified in this manual. The recovery UKI is enabled by default on UEFI template installs and described from the backend module and scripts. No end-to-end recovery boot is recorded in the repository documentation.

## What this covers

How the recovery UKI is built and removed, how the boot order service keeps the Ojuny firmware entries first, how to use the recovery path without USB media, what the separate ojuny ESP layout contains, and which recovery commands exist. It does not replace a backup or repair a corrupted boot partition.

## Switch and defaults

The Secure Boot page holds the recovery switch, under Boot entries, labelled "Enable recovery UKI":

```nix
ojuny.recovery.enable = true;
```

It is on by default in the template. Turning it off removes the recovery UKI, its service and its firmware entry. It does not change the primary systemd-boot or rEFInd boot path. The attended installer enables the recovery UKI by default.

The Console template carries the same Secure Boot module and recovery backend. The Home Server template documents NixOS generations and service-level recovery instead of a custom factory-reset or disk-replacement flow.

## What it installs

The backend builds a Unified Kernel Image from the current generation and writes it to the ojuny ESP:

```text
EFI/ojuny/recovery/ojuny-recovery.efi
```

The build reads `/run/current-system/boot.json`, falling back to `/nix/var/nix/profiles/system/boot.json`. It uses the bootspec kernel and initrd, builds the command line from `init` plus `kernelParams`, passes `/etc/os-release`, and runs `ukify` to produce the image. A marker `.ojuny-recovery-version` holding `ukify-v1:<toplevel>` avoids rebuilding the same image on every boot.

When the Lanzaboote key directory exists under `boot.lanzaboote.pkiBundle` (default `/var/lib/sbctl`), the script writes `/var/lib/ojuny/sbctl.conf`, signs the UKI with `sbctl` when needed, and reports the signing state. It writes `/var/lib/ojuny/recovery.json` with:

- `schema`
- `generated_at`
- `enabled`
- `toplevel`
- `uki`
- `signed` (`signed`, `unsigned` or `not-required`)

The build runs from a NixOS activation script on EFI systems and from `ojuny-recovery.service` at boot after `local-fs.target`. The service is gated on `/sys/firmware/efi` and on the ESP mount point being mounted. The recovery backend uses `boot.loader.efi.efiSysMountPoint`; the multiboot helper uses the XBOOTLDR mount point when one is configured and the ESP otherwise.

Turning the switch off runs the cleanup service, which removes the UKI from the `sbctl` file database, deletes the recovery directory and manifest, and deletes the `Ojuny Recovery` firmware entry with `efibootmgr`.

The UKI is a single signed EFI file. It boots the installed system without systemd-boot, rEFInd or the loader entries.

## Firmware entry and boot order

The boot order service maintains two entries on the ojuny ESP:

- `Linux Boot Manager`
- `Ojuny Recovery`

It asserts only that these two are the top two internal entries, in that order. External entries keep their exact positions. Other internal systems keep their relative order below the two Ojuny entries. The service rewrites only the slots already occupied by internal OS entries and does nothing when the order is already correct, so a plugged-in USB drive is not forced above or below ojuny. Internal entries are detected by loader path, and USB entries are excluded.

If an entry exists but is missing from `BootOrder`, the service inserts it above the first internal entry and logs the change to the journal. The service uses `efibootmgr`, runs at boot after the recovery and multiboot services, and is gated on `/sys/firmware/efi`. It also exits cleanly when the boot source, parent disk, partition number, partition UUID or boot order cannot be read.

The installer applies the rule once, after install. It saves the firmware order before the install, restores it afterwards, and inserts `Linux Boot Manager` above the first internal entry. This undoes the one-time move to the top that `bootctl install` performs, so external entries keep their positions on devices whose firmware stores them in `BootOrder`. The recovery entry is added by the service on the first boot.

If Windows resets the boot order, boot ojuny once from the firmware menu. The service restores the order. You can also start the service directly:

```console
$ ojuny bootorder status
$ sudo ojuny bootorder fix
```

`ojuny bootorder status` runs `efibootmgr -v`. `sudo ojuny bootorder fix` requires root, starts `ojuny-bootorder.service`, and prints the status again.

## No-USB recovery

The recovery UKI is a backup boot path for a broken systemd-boot or rEFInd when the ojuny ESP is intact:

1. Reboot and open the firmware boot menu.
2. Select `Ojuny Recovery`.
3. The UKI boots NixOS directly.
4. Repair the primary bootloader with `sudo ojuny rebuild boot`.

This does not cover a corrupted ojuny ESP. The UKI lives on the same ESP. If the ESP is unreadable, use the firmware boot-from-file option or a live USB. If the recovery entry is missing, check that the switch is on, that the machine is UEFI, and that the build succeeded.

## Commands

`ojuny recovery status` reads `/var/lib/ojuny/recovery.json` and prints the UKI path, signing state, generation and last build time; when the manifest is unreadable it reports that the recovery UKI is not enabled or has not been built yet. `sudo ojuny recovery rebuild` requires root and starts `ojuny-recovery.service`, which still needs an EFI system and mounted ESP to build. The `Commands` page in the `cli` module lists the `recovery`, `bootorder`, and `multiboot` commands.

## Separate ojuny ESP

The recovery UKI lives on the 4 GiB ojuny ESP alongside systemd-boot, rEFInd, kernels, initrds, and loader entries. The Windows ESP is not mounted or modified, so Windows updates can rebuild it without removing the ojuny bootloader or recovery UKI. The `Multiboot` page in the `multiboot` module covers the full Windows layout, rEFInd routing, and BitLocker startup path. The boot generation limit is on the `System configuration` page in the `core` module.

## Limits

- The recovery UKI is x86_64 only, matching the template.
- Secure Boot requires the UKI to be signed with a key enrolled in the firmware. Without Lanzaboote keys the script reports `not-required` and does not sign.
- The firmware must be able to boot the ojuny ESP through its NVRAM entry or its boot-from-file menu.
- No end-to-end recovery boot or boot-order repair has a recorded run in this manual.

## Sources

- [Recovery design](https://github.com/ojuny-project/ojuny-template/blob/main/docs/10-recovery.md)
- [Recovery backend](https://github.com/ojuny-project/ojuny-template/blob/main/modules/backend/01-system/13-recovery-backend.nix)
- [Recovery UKI script](https://github.com/ojuny-project/ojuny-template/blob/main/modules/backend/01-system/recovery-uki.sh)
- [Recovery cleanup script](https://github.com/ojuny-project/ojuny-template/blob/main/modules/backend/01-system/recovery-cleanup.sh)
- [Boot order script and service](https://github.com/ojuny-project/ojuny-template/blob/main/modules/backend/01-system/bootorder.sh)
- [ojuny CLI recovery and bootorder commands](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-cli/lib/subtrees/recovery.sh)
- [Home Server recovery notes](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/docs/recovery.md)
