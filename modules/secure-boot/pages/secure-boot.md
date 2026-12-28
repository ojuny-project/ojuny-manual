# Secure Boot

> Status: unverified in this manual. Secure Boot is an optional, manual, best-effort post-install flow for UEFI systems that already boot with systemd-boot. The installers do not enable it, and no end-to-end enrollment has a recorded run in the template documentation.

## What this covers

How the Ojuny template exposes Lanzaboote Secure Boot, how the Secure Boot settings page drives the setup and repair flow, which `sbctl` and `ojuny secureboot` commands exist, and what the flow does not protect against. It does not replace firmware documentation or provide a recovery guarantee.

## Requirements and boundary

The supported boundary is narrow:

- UEFI firmware only. A BIOS install with GRUB cannot use this flow.
- systemd-boot only. Lanzaboote replaces the systemd-boot module, so the boot loader must already be systemd-boot.
- The firmware must be able to enter Setup Mode. Some firmware cannot.
- Windows and BitLocker users must export and confirm the BitLocker recovery key before enrolling anything.

Check the current boot before changing configuration:

```console
$ bootctl status
System:
     Firmware: UEFI 2.70 (Lenovo 0.4720)
  Secure Boot: disabled (disabled)
 TPM2 Support: yes
 Boot into FW: supported

Current Boot Loader:
      Product: systemd-boot 251.7
```

If the machine booted in BIOS mode or uses GRUB, stop. The template asserts against enabling Secure Boot on a GRUB install through `boot.lanzaboote.enable` and the GRUB option. The module also forces both the systemd-boot and GRUB loader options off when Lanzaboote is enabled.

Enrolling keys changes PCR measurements. Windows may demand the BitLocker recovery key on the next boot, so keep that key available outside the machine being changed.

## Template configuration

The template already imports Lanzaboote and exposes the controls on the Secure Boot page. The relevant defaults in `modules/07-system/00-secureboot.nix` are:

```nix
boot.lanzaboote.enable = false;
boot.lanzaboote.pkiBundle = "/var/lib/sbctl";
environment.systemPackages = [ pkgs.sbctl ];
```

The same file holds the two boot-entry switches described in the Multiboot and Recovery modules: `ojuny.multiboot.enable` (off by default) and `ojuny.recovery.enable` (on by default). The Console template carries the same Secure Boot page and backend.

When Lanzaboote is off, a cleanup service runs at boot on EFI systems and removes stale Lanzaboote payloads from the boot mount: `EFI/Linux/nixos-generation-*.efi`, `EFI/nixos/kernel-*.efi` and `EFI/nixos/initrd-*.efi`. It only runs when the boot mount point is mounted.

## Create the keys

The keys are written to `/var/lib/sbctl`. The secret key is readable by root only. The template points `boot.lanzaboote.pkiBundle` at that directory. Do not delete or replace the bundle after enrollment unless you intend to enroll again.

```console
$ sudo sbctl create-keys
$ sudo ojuny secureboot create-keys
```

Both commands run `sbctl create-keys`; the Ojuny CLI wrapper requires root. Existing keys in `/var/lib/sbctl` are kept unless you explicitly remove them.

## Enable Lanzaboote and rebuild

In the settings GUI, open Secure Boot and enable the switch. The setup dialog is stage-driven: it stages key creation, writes the Lanzaboote configuration, and runs the rebuild command from `~/.config/nix-settings-gui/config.json`. The template default rebuild command is `sudo ojuny rebuild`.

By hand, the change is:

```nix
boot.lanzaboote.enable = true;
boot.lanzaboote.pkiBundle = "/var/lib/sbctl";
environment.systemPackages = [ pkgs.sbctl ];
```

After the change, build and activate with `sudo ojuny rebuild`. Use `sudo ojuny rebuild boot` if the running session should stay untouched until the next boot.

After the rebuild, check signatures:

```console
$ sudo sbctl verify
$ ojuny secureboot verify
```

Expected entries include the signed `BOOTX64.EFI`, the signed `nixos-generation-*.efi`, and the signed `systemd-bootx64.efi` on the boot partition. Unsigned kernel files under `/boot/EFI/nixos/` are expected.

## Put the firmware in Setup Mode

The firmware accepts enrolled keys only in Setup Mode. Enter firmware settings from the boot menu or with:

```console
$ systemctl reboot --firmware-setup
```

ThinkPad:

1. Open the Security tab and the Secure Boot entry.
2. Enable Secure Boot.
3. Select "Reset to Setup Mode".
4. Save and exit.

Framework:

1. Open "Administer Secure Boot".
2. For "PK Options", "KEK Options" and "DB Options", select "Delete", then select each item and confirm "Delete this signature".
3. Save and exit.

Do not select "Erase all Secure Boot Settings" on Framework. The firmware is bugged on most models and the manual deletion path is the supported one.

Other boards usually have no explicit Setup Mode entry. Erase the existing Platform Key instead. Microsoft Surface devices should keep Secure Boot disabled in firmware; disabling it places the firmware in Setup Mode, and Lanzaboote enables Secure Boot after enrollment.

## Enroll the keys

Boot back into NixOS and enroll the keys. Include the Microsoft certificates so option ROMs and Windows signatures keep working:

```console
$ sudo sbctl enroll-keys --microsoft
Enrolling keys to EFI variables...
With vendor keys from microsoft...✓
Enrolled keys to the EFI variables!
```

The Ojuny CLI wrapper `sudo ojuny secureboot enroll` runs plain `sbctl enroll-keys` without vendor flags. Use `sbctl` directly when you need `--microsoft` or firmware built-in keys.

On Framework laptops, add `--firmware-builtin` so the keys pre-provisioned by the firmware stay enrolled. Vendor firmware updates need them:

```console
$ sudo sbctl enroll-keys --microsoft --firmware-builtin
```

On Framework, also open "Administer Secure Boot" again, enable "Enforce Secure Boot", save and exit, then reboot.

Check the result:

```console
$ bootctl status
System:
  Secure Boot: enabled (user)
```

`enabled (user)` means the firmware is enforcing the keys you enrolled.

## The dbx caution

Do not select "Clear All Secure Boot Keys" in firmware setup. It drops the Forbidden Signature Database (`dbx`) and weakens the boot chain.

After enrolling with `--microsoft`, check that `dbx` is not empty:

```console
$ ls -l /sys/firmware/efi/efivars/dbx-*
```

If the file is missing or empty, select "Restore Secure Boot to Factory Settings" in the firmware, then repeat the Setup Mode steps and enroll again. On Framework this is done from the "Administer Secure Boot" menu.

## Settings GUI flow and repair

The Secure Boot card attaches to `boot.lanzaboote.enable`. It reads firmware and key state from `bootctl`, `sbctl status` and `sbctl verify`, and refuses to run unless the machine booted in UEFI mode.

The setup dialog derives the next step from live state: keys, configuration, rebuild, clearing firmware keys, enrollment, enabling Secure Boot, verification, and done. A reboot or firmware change resumes at the right step instead of restarting.

Enrollment is offered only when `sbctl status` reports `Setup Mode: Enabled`. If the firmware is in user mode with old or different keys, the flow shows a reboot-into-firmware step with instructions for resetting to Setup Mode. After enrollment it shows a separate reboot-into-firmware step for enabling Secure Boot. That step does not tell you to reset to Setup Mode.

The card also has `Repair Secure Boot keys`. In Setup Mode it re-enrolls the current `/var/lib/sbctl` bundle. Otherwise it shows the reset instructions and a reboot-to-firmware button. This is the recovery path when Secure Boot stops booting after a reinstall or key change.

Key creation and enrollment run in the configured terminal. Enrollment writes a success marker only after `sbctl enroll-keys` succeeds, so a failed enrollment does not advance the flow. The rebuild uses the same terminal command.

## CLI commands

`ojuny secureboot` wraps `sbctl`. Mutating commands require root.

| Command | Behavior |
| --- | --- |
| `ojuny secureboot status` | Runs `sbctl status`. |
| `ojuny secureboot verify` | Runs `sbctl verify`. |
| `sudo ojuny secureboot list` | Lists enrolled files through `sbctl list-files`; retries without landlock if a database entry points at a missing path. |
| `sudo ojuny secureboot sign <file>` | Signs one file with `sbctl sign`. |
| `sudo ojuny secureboot sign-all` | Runs `sbctl sign-all`. |
| `sudo ojuny secureboot bundle` | Runs `sbctl bundle`. |
| `sudo ojuny secureboot enroll` | Runs `sbctl enroll-keys` with no vendor flags. |
| `sudo ojuny secureboot create-keys` | Runs `sbctl create-keys`. |
| `sudo ojuny secureboot reset` | Confirms, then runs `sbctl reset`. |

## Interaction with multiboot and recovery

The optional Multiboot rEFInd helper is chainloaded by systemd-boot; it does not replace systemd-boot or Lanzaboote. Under Secure Boot the helper must be signed with the same `sbctl` keys. If Lanzaboote measured boot is enabled, adding the helper changes the PCR 4 measurements and the pcrlock policy must be re-enrolled.

The optional recovery UKI is also signed with the same `sbctl` keys when the bundle exists. It is a direct firmware boot path that does not depend on systemd-boot or rEFInd, and it is x86_64 only.

The helper can start Windows because Windows Boot Manager is Microsoft signed when the Microsoft keys are enrolled. Another Linux distribution can only start when its boot loader is signed by a key the firmware trusts.

## Limits

- The flow is UEFI and systemd-boot only. BIOS installs with GRUB are unsupported.
- The firmware must expose Setup Mode. Some firmware cannot.
- The installers produce an unsigned system. There is no installer key enrollment, installer option, signing infrastructure or key server.
- The flow is best-effort and provides no automatic rollback. A wrong key or firmware setup can leave the machine unbootable.
- Enrolling keys can invalidate BitLocker measurements. Keep the recovery key available.
- Secure Boot does not make Ojuny a security-focused distribution and does not guarantee that a modified system stays secure.
- The GUI card behavior is described from the template documentation; no full enrollment or repair session has a recorded run here.

## Sources

- [Secure Boot flow](https://github.com/ojuny-project/ojuny-template/blob/main/docs/06-secure-boot.md)
- [Secure Boot module](https://github.com/ojuny-project/ojuny-template/blob/main/modules/07-system/00-secureboot.nix)
- [Lanzaboote cleanup service](https://github.com/ojuny-project/ojuny-template/blob/main/modules/backend/01-system/lanzaboote-cleanup.sh)
- [ojuny CLI secureboot commands](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-cli/lib/subtrees/secureboot.sh)
- [Lanzaboote](https://github.com/nix-community/lanzaboote)
- [Console template Secure Boot module](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/05-system/02-secureboot.nix)
