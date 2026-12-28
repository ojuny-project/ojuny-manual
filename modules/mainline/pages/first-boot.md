# First boot

> Status: untested. This page describes what the generated configuration is expected to do. No first boot has been recorded end to end, and no hardware profile is marked tested in the repository.

## What this covers

The first login after a template setup or installer run: the greeter and session, the network, the display, the hardware profile, the settings menu, the account password, desktop changes, the optional Secure Boot flow, committing the flake and verifying the result. It does not cover the install itself, recovery from a failed boot or the full settings reference. See [Mainline template](overview.md) for generated files and [Settings pages](settings-pages.md) for the page map.

## Log in

Remove the installation media before restarting. At the greeter, select the Ojuny session and log in with the account written by the setup generator or installer. The greeter is the Dux greeter (`programs.dms-greeter`) with the sway compositor; the session starts MangoWM and then Dux Modular Shell. The greeter auto-login option is off by default.

If the machine boots to a text login, the graphical session did not start. Check the journal or boot log from the TTY, then inspect the Login page configuration after logging in. Plymouth quits before the greeter starts and retains its last frame until the session draws.

## Connect to the network

NetworkManager is enabled on the Networking page. Connect through the desktop control center's network widget or use NetworkManager tooling directly. The Networking page also owns the firewall, DNS resolvers, static hosts, the WireGuard profile folder and Wi-Fi power saving.

WireGuard profile files placed in `~/.config/ojuny/wireguard` (or the configured profile directory) are imported into NetworkManager and appear in the Dux VPN panel. Removing a file removes its imported profile. `Connect VPN at boot` enables autoconnect for one named profile and disables it for the others.

An unattended install does not configure Wi-Fi. Use a wired connection for the first boot, then join a wireless network from the control center or the Networking page.

## Check the display

Open the Display page and add the outputs the machine actually reports. The template starts with an empty monitor table; the output name is the monitor identity. Set resolution, refresh rate, scale, position, HDR and tearing options before tuning the bar, gaps or borders. A monitor that is replaced needs the old row removed and the new one added. Auto rotation uses `iio-sensor-proxy` and has no effect on a machine without an accelerometer.

`SUPER+K` opens the searchable keybind menu. If a display change makes the screen unreadable, switch to a TTY with `Ctrl+Alt+F2`, edit the monitor entries in `modules/02-core/01-display.nix`, and apply with `sudo ojuny rebuild`.

## Review the hardware profile

The hardware report at `modules/facter.json` is written by `generate-hw` or the installer when `nixos-facter` can run. Open the Hardware profile page. It shows the detected model, selected profile, coverage state, effective GPU layout and GPU source.

If the detected profile is wrong, choose a profile in the dropdown, then apply the choice without running a root hardware probe:

```sh
cd ~/repos/nix-flake
nix run .#regenerate-hardware -- --profile-only
git add modules/backend/00-hardware-quirks.nix
```

A concrete profile is a manual override and wins over detection. An unmatched machine writes no `nixos-hardware` import and the command reports `unmatched`; an unsupported row writes no import and reports the profile as `unsupported`. Coverage rows are all `untested` or `unsupported` in this repository pass. If the facter report is missing or the probe failed, the profile stays on `auto` and falls back according to the facter report and hardware table.

## Open the settings menu

Start `nix-settings-gui` from the application menu. Every page with an `@menu` header appears as one menu, grouped by its `category` string and ordered by `order`; the left pane lists one menu per annotated page. Use the search field to find a page by name and the system-only checkbox to hide pages the current host does not import.

Changes are staged until saved. `Save & rebuild` writes the Nix files and runs the rebuild command configured for the settings GUI. Defaults come from `/etc/nix-settings-gui/integration.json` (the rebuild command is `sudo ojuny rebuild`), and user overrides come from `~/.config/nix-settings-gui/config.json`; the Configure panel writes that user file when saved.

Some runtime values carry an apply command and reach the running session as they change when immediate apply is on. Layout edits, bar presets that need a rebuild and package changes wait for the next rebuild. Unless the password and account are being changed, the usual command on an installed system is:

```sh
sudo ojuny rebuild
```

Use `sudo ojuny rebuild boot` when the running session should stay untouched until the next boot.

## Set the password and account

`users.mutableUsers` is `false`. The account password is a hash in `modules/01-users/01-user.nix`, so a runtime `passwd` change is not the supported path. Change the password on the Users page and rebuild. The Users widget manages `users.users` and, with `homeManager = true`, the sibling home-manager user block.

A hash in the flake rolls back with the configuration. If you enable mutable users, account state becomes imperative and does not roll back with the flake. The setup script's default groups are `networkmanager`, `wheel`, `video` and `input`, and the default login shell is zsh.

## Change the desktop

The bar, dock, launcher, dashboard, control center and application menu are Dux Modular Shell surfaces. The dock is off by default. Bar presets and their layouts come from `ojuny-desktop`; the template keeps the preset dropdown, the custom bar editor and the widget catalog. Edits to layout and bar presets wait for a rebuild.

The Theme page selects a base16 colour scheme pinned by the Stylix and settings-GUI inputs; the default palette is `everforest-dark-hard`. Wallpaper presets are recolored from the active palette, while a custom image is used as-is. Wallpaper cycling and other session state live in `~/.local/state/dms`, which stays writable. Generated configuration files are symlinks into the Nix store, so do not edit them in place.

The theme picker is a desktop session control. It is not available in the terminal reader.

Other runtime controls, including brightness, volume, monitor gamma, night light and sound effects, can apply immediately through their configured apply commands where the page provides one. Settings that rebuild Nix modules wait for the rebuild.

## Optional: Secure Boot

Secure Boot is available only on UEFI systems that already boot with systemd-boot. It is not available on a BIOS install with GRUB, and the installer does not enable it. If Windows or BitLocker is present, export and confirm the BitLocker recovery key before enrolling keys; enrollment changes PCR measurements and Windows may demand the key on the next boot.

The Secure Boot page drives a stage-based flow from live firmware and key state:

1. Check that `bootctl status` reports UEFI and systemd-boot.
2. Create keys under `/var/lib/sbctl` with `sudo sbctl create-keys`, then enable Secure Boot on the page and rebuild with `sudo ojuny rebuild`.
3. Verify signatures with `sudo sbctl verify`.
4. Put the firmware in Setup Mode from the firmware menu or `systemctl reboot --firmware-setup`. Reset the Platform Key or delete the listed signatures as appropriate for the board.
5. Enroll keys with `sudo sbctl enroll-keys --microsoft`; on Framework add `--firmware-builtin`. Do not clear the signature database (`dbx`).
6. Enable Secure Boot in firmware and check that `bootctl status` reports `enabled (user)`.

The page offers enrollment only when `sbctl status` reports Setup Mode enabled, shows separate firmware reboot steps for resetting to Setup Mode and enabling Secure Boot, and provides a `Repair Secure Boot keys` action. A failed enrollment does not advance the flow. The optional multiboot rEFInd helper and recovery UKI are signed with the same keys; enabling measured boot changes the PCR 4 policy and requires re-enrollment. If the `dbx` variable is missing or empty, restore the firmware Secure Boot factory settings and enroll again.

## Commit the configuration

The flake is a git repository. Commit after a successful rebuild so the next change and any patch stay reviewable:

```sh
cd ~/repos/nix-flake
git status
git add -A
git commit -m "configure ojuny"
```

If the setup used a prepared fork or an origin, push the commit to the remote. Without an origin, the repository stays local.

## Verify

The session should reach the desktop, `SUPER+K` should open the keybind menu, and `nix-settings-gui` should list the pages the host imports. The Hardware profile page should show the detected model and selected profile. Check the boot log and session journal if a surface is missing.

On a UEFI system with the optional recovery and multiboot helpers, the `ojuny` CLI can report their state:

```sh
ojuny recovery status
ojuny bootorder status
ojuny multiboot status
```

Secure Boot, when configured, should report `enabled (user)` from `bootctl status`. No repository records a transcript of this first boot.

## Limits

- No first boot has been recorded end to end. Hardware detection is checked against a profile table, and no profile row is marked tested on Ojuny hardware.
- Secure Boot is a manual, best-effort flow with no recovery guarantee. A bad key or firmware setting can leave the machine unbootable. The flow does not work on BIOS or GRUB installs and does not cover BitLocker key recovery.
- The multiboot helper is UEFI only and off by default. The recovery UKI is x86_64 only and lives on the same ESP, so it does not help if that ESP is corrupted.
- Unattended ISO installs have no Wi-Fi configuration; use a wired connection for the first boot.
- The first-boot page describes the current generated configuration, but disk and memory use are not measured and the setup path has no full-run transcript.
- The setup source contains a test-only branch for the username `den` that activates the temporary SSH test module. Do not use that name for a real account.
- `system.stateVersion` and `home.stateVersion` are not exposed in the settings GUI and must not be changed to match a later release.
- The settings scanner only edits existing annotated values. Options inside lists, `map`, `forEach`, `lib.mkMerge`, `lib.optionalAttrs` or wrapped in a function call are not editable in the GUI; change the module shape instead.

## Sources

- [ojuny-template README](https://github.com/ojuny-project/ojuny-template#readme)
- [Architecture and login page](https://github.com/ojuny-project/ojuny-template/blob/main/docs/01-architecture.md)
- [Host setup and generated files](https://github.com/ojuny-project/ojuny-template/blob/main/docs/03-host-setup.md)
- [Settings GUI limitations](https://github.com/ojuny-project/ojuny-template/blob/main/docs/05-settings-gui-limitations.md)
- [Hardware coverage](https://github.com/ojuny-project/ojuny-template/blob/main/docs/hardware-coverage.md)
- [Secure Boot](https://github.com/ojuny-project/ojuny-template/blob/main/docs/06-secure-boot.md)
- [Settings menu taxonomy](https://github.com/ojuny-project/ojuny-template/blob/main/docs/02-settings-menu.md)
- [Recovery](https://github.com/ojuny-project/ojuny-template/blob/main/docs/10-recovery.md)
- [Multiboot](https://github.com/ojuny-project/ojuny-template/blob/main/docs/09-multiboot.md)
