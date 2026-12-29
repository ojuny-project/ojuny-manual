# Anti-cheat

> Status: the runtime preparation and EACv2 boot-mode module exist and the repository documents the flow. EACv2 is experimental, no game is guaranteed to work, and the template is not hardware-tested.

## What this covers

How the console template prepares for Easy Anti-Cheat (EAC) and BattlEye, the Steam-side steps required for each game, the experimental EACv2 CachyOS-signed kernel boot mode, its firmware requirements, setup, diagnostics and limits. It does not install anti-cheat runtimes or change game developer support.

## What the page does and does not do

Linux support for Easy Anti-Cheat and BattlEye is a per-game decision made by the developer. No local setting makes an unsupported game work. The Anti-cheat page has two layers: runtime preparation for anti-cheat games in general, and an optional EACv2 boot mode that uses the CachyOS-signed kernel.

The page does not install EAC or BattlEye itself. The developer must enable Linux support and ship the Linux anti-cheat module, and Steam must install the matching Proton runtime.

## Runtime preparation

Runtime preparation is on by default on the Anti-cheat page.

| Control | Default | Effect |
| --- | --- | --- |
| Runtime preparation | on | Master switch for the device settings below. |
| Unprivileged user namespaces | on | Sets `user.max_user_namespaces = 2147483647`; disabling sets it to 0. Proton and the EAC and BattlEye runtimes create user namespaces to sandbox the game. |
| 32-bit graphics | on | Enables `hardware.graphics.enable32Bit` for Proton and the Windows anti-cheat client inside the prefix. |
| Raise max map count | on | Sets `vm.max_map_count = 1048576` for large games and the anti-cheat client. |
| Proton log | off | Exports `PROTON_LOG=1` so Proton writes `steam-<appid>.log` to the home directory. Use it for diagnosis and turn it off afterwards. |

The page also requires Steam and asserts if Steam is disabled.

Steam-side requirements for a game:

1. Launch through Steam, not by running the executable directly.
2. Install `Proton EasyAntiCheat Runtime` and `Proton BattlEye Runtime` from Library and Tools.
3. Select a Proton version per game under Properties and Compatibility.
4. After a failed start, verify the game files or delete `steamapps/compatdata/<appid>` and let Steam recreate the prefix.

## EACv2 boot mode

Epic's EACv2 does not load a kernel module. It uses eBPF and verifies how the system booted. The EAC boot mode combines the CachyOS EAC kernel and signed systemd-boot into a chain. Enabling the **EACv2 boot mode** switch (advanced, off by default) installs that chain through the `nix-cachyos-kernel` input and creates an `eac-gaming` specialisation. The normal boot entry keeps the regular kernel.

When enabled, the module:

- Disables Lanzaboote through a forced override and enables the CachyOS signed bootloader, TPM 2.0 support and EFI variable writes.
- Creates `specialisation.eac-gaming` with `cachyos-eac.enable`, `services.epic-eac.enable` and a forced `pkgs.cachyosKernels.linuxPackages-cachyos-eac` kernel package.
- Installs `mokutil`, `sbctl` and the CachyOS EAC signing key package.
- Stages the CA at `/var/lib/sbctl/keys/custom/cachyos-eac-ca.der`. It does not enroll the CA.

### Requirements

- UEFI x86_64 with Secure Boot, TPM 2.0 and IOMMU enabled in firmware. AMD IOMMU is AMD-Vi; Intel is VT-d. General firmware and Secure Boot enrollment steps belong to Secure Boot in secure-boot.
- systemd-boot. The CachyOS signed systemd-boot is used while EACv2 is on; Lanzaboote is disabled. GRUB and rEFInd are not supported for the EAC entry.
- Secure Boot must trust the CachyOS EAC CA. In Setup Mode, enroll the staged CA alongside existing keys.
- Measured boot into TPM 2.0 by the signed systemd-boot.
- Kernel lockdown in integrity mode, signed modules only, kexec disabled and BPF LSM active. The CachyOS EAC module sets `lockdown=integrity`, `lsm=landlock,lockdown,yama,integrity,bpf`, `iommu.passthrough=0`, `intel_iommu=on`, `module.sig_enforce=1`, `sysctl.kernel.kexec_load_disabled=1` and `kernel.kexec_load_disabled=1`.
- NVIDIA: Turing or newer uses the open module (`hardware.nvidia.open = true` on the Graphics page); Maxwell, Pascal and Volta use the proprietary module (`false`). Leave `hardware.nvidia.package` unset; the EAC kernel package selects the matching signed userspace and module. AMD and Intel use their normal drivers. NVIDIA branch details belong to Graphics in graphics.
- No unsigned DKMS or arbitrary out-of-tree modules in the EAC boot. Only the signed CachyOS NVIDIA, Realtek r8125 and ZFS modules are supported.

### Setup

1. Back up boot files and keep a recovery method. Keep the LUKS passphrase or BitLocker recovery key available. Secure Boot enrollment risks are covered in Secure Boot in secure-boot.
2. Enable Secure Boot, TPM 2.0 and IOMMU in firmware. Reboot into firmware with `systemctl reboot --firmware-setup`.
3. Enable **EACv2 boot mode** on the Anti-cheat page and rebuild with `sudo ojuny rebuild`; use `sudo ojuny rebuild boot` to keep the running session untouched until the next boot. Build and rebuild in cli covers the rebuild modes. Reboot to use the new specialisation.
4. The CA is staged at `/var/lib/sbctl/keys/custom/cachyos-eac-ca.der`. In Setup Mode, enroll it together with your own keys:

```sh
sudo sbctl enroll-keys --append --partial db --custom --ignore-immutable
```

Do not replace existing keys. Enroll the CachyOS EAC CA alongside them.
5. Enable Secure Boot in firmware.
6. Reboot and select the `eac-gaming` specialisation in systemd-boot. It uses the CachyOS signed EAC kernel and the stricter kernel parameters.
7. For Epic's installer, the `epic-eac` service is enabled. Run the game through Epic's official launcher and approve its authorization prompt.

Do not re-sign the EAC kernel or the CachyOS signed systemd-boot. Do not generate a self-signed UKI for the EAC entry; EAC no longer recognizes it.

## Diagnostics

- EAC service log: `steamapps/compatdata/<appid>/pfx/drive_c/users/steamuser/AppData/Roaming/EasyAntiCheat/service.log`.
- Proton log: enable the `Proton log` switch, reproduce the failure, then read `steam-<appid>.log` in the home directory.
- Secure Boot and CA state: `sbctl status`, `mokutil --sb-state`.
- TPM state: `systemd-analyze has-tpm2` or `tpm2_getcap properties-fixed`.
- IOMMU: `dmesg | grep -e DMAR -e IOMMU` or check `/sys/kernel/iommu_groups`.

## Limits

- EACv2 boot mode is experimental. It is not a general compatibility switch and no game is guaranteed to work.
- The CachyOS signed kernel is x86_64 only and requires systemd-boot. GRUB and rEFInd are not supported for the EAC entry.
- Secure Boot, TPM 2.0, IOMMU and TPM measured boot are firmware features. The template sets the OS side but cannot enable them.
- The page cannot enroll keys or change firmware trust. Enrollment is a manual, one-time operation with a recovery path, and a bad key or firmware change can make the machine unbootable.
- Only signed CachyOS NVIDIA, Realtek r8125 and ZFS modules are supported in the EAC boot. Unsigned out-of-tree modules and arbitrary DKMS modules are outside this mode.
- The runtime preparation does not make an unsupported title work. The developer must enable Linux support and Steam must install the matching anti-cheat runtime.

## Sources

- [Anti-cheat documentation](https://github.com/ojuny-project/ojuny-console-template/blob/main/docs/anti-cheat.md)
- [ojuny-console-template README](https://github.com/ojuny-project/ojuny-console-template#readme)
- [Anti-cheat page](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/03-steam/anticheat.nix)
- [Anti-cheat backend](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/backend/03-steam/anticheat-backend.nix)
