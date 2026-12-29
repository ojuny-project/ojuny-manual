# First boot

> Status: untested. This page describes what the generated configuration is expected to do. No first boot has been recorded end to end, and no hardware profile is marked tested in the repository.

## What this covers

The first login after a template setup or installer run and the expected checks: the greeter and session, network, display, hardware profile, settings menu, account password, desktop changes, optional Secure Boot, committing the flake and verifying the result. Shared procedures live on their owning pages: `Settings menu` in `settings-menu`, `Users and accounts` in `users`, `Secure Boot` in `secure-boot`, `Multiboot` in `multiboot`, `Recovery` in `recovery`, `Hardware configuration` in `hardware`, the desktop pages and `Configuration` in `ojuny-desktop`, and `Build and rebuild` in `cli`. This page does not cover the install itself or the full settings reference. See [Mainline template](overview.md) for the repository and template facts and [Settings pages](settings-pages.md) for the page map.

## Log in

Remove the installation media before restarting. At the greeter, select the Ojuny session and log in with the account written by the setup generator or installer. The greeter, session, compositor and auto-login behavior are on the `The session` page in `ojuny-desktop`.

If the machine boots to a text login, the graphical session did not start. Check the journal or boot log from the TTY, then inspect the Login page configuration after logging in. Plymouth quits before the greeter starts and retains its last frame until the session draws.

## Connect to the network

NetworkManager is enabled on the Networking page. Connect through the desktop control center's network widget or use NetworkManager tooling directly. Network behavior, firewall, DNS, static hosts, WireGuard profiles and Wi-Fi settings are on the `Networking` page in `networking`.

An unattended install does not configure Wi-Fi. Use a wired connection for the first boot, then join a wireless network from the control center or the Networking page.

## Check the display

Open the Display page and add the outputs the machine actually reports; monitor
rules and limits are on the `Windows and workspaces` page in `ojuny-desktop`.

`SUPER+K` opens the searchable keybind menu. If a display change makes the screen unreadable, switch to a TTY with `Ctrl+Alt+F2`, edit the monitor entries in `modules/02-core/01-display.nix`, and apply with `sudo ojuny rebuild`.

## Review the hardware profile

The Hardware profile page shows the detection result; the report, override
procedure and shared behavior are on the `Hardware configuration` page in
`hardware`.

## Open the settings menu

Start `nix-settings-gui` from the application menu. The window, save flow and rebuild options are documented on the `Settings menu` page in `settings-menu`. Apply changes with `sudo ojuny rebuild`; the switch, boot, test and rollback forms are on the `Build and rebuild` page in `cli`.

## Set the password and account

Change the password on the Users page and rebuild with `sudo ojuny rebuild`; a
runtime `passwd` change is outside the supported workflow. Account behavior,
the generated module and the Users widget are documented on the `Users and
accounts` page in `users`.

## Change the desktop

Use the Theme page to select the palette and wallpaper, and use the Dux surfaces for the bar, dock, launcher, dashboard, control center and application menu. Layout edits and bar presets wait for the next rebuild. Generated configuration and desktop behavior are documented on the `Configuration` page and the other desktop pages (`The session`, `Surfaces`, `Keybinds`) in `ojuny-desktop`.

## Optional: Secure Boot

Follow the manual post-install enrollment, repair and verification flow on the `Secure Boot` page in `secure-boot`; it covers the UEFI and systemd-boot requirement and the BitLocker recovery key warning.

The optional multiboot helper is documented on the `Multiboot` page in `multiboot`; the recovery UKI and boot order are documented on the `Recovery` page in `recovery`.

## Commit the configuration

The flake is a git repository. Commit after a successful rebuild so the next change and any patch stay reviewable. The commit, push and reload flow is on the `Lifecycle operations` page in `lifecycle`.

## Verify

The session should reach the desktop, `SUPER+K` should open the keybind menu, and `nix-settings-gui` should list the pages the host imports. The Hardware profile page should show the detected model and selected profile. Check the boot log and session journal if a surface is missing.

On a UEFI system with the optional recovery and multiboot helpers, the `ojuny` CLI can report their state:

```sh
ojuny recovery status
ojuny bootorder status
ojuny multiboot status
```

Secure Boot, when configured, should report `enabled (user)` from `bootctl status`.

## Limits

Topic-specific limits are on their owning pages: `Secure Boot` in `secure-boot`,
`Multiboot` in `multiboot`, `Recovery` in `recovery`, `Hardware configuration`
in `hardware`, `Users and accounts` in `users`, `Settings menu` and `Menu and
option annotations` in `settings-menu`, and `Build and rebuild` in `cli`.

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
