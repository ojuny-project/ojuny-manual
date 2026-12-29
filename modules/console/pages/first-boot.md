# Console first boot

> Status: untested. This page describes the implemented configuration and the expected first power-on journey. No first boot or hardware install is recorded, and the template is not hardware-tested.

## What this covers

The first power-on after a console template install: the Boot path, network access, display and audio adjustment, controller pairing, Steam sign-in, reaching the web settings GUI and verification. Session, auto-login, greeter and recovery behavior belong to Console desktop session and Console desktop options in console-desktop. [Console management](management.md) covers the remote settings surface.

## Before first boot

- Install through an Ojuny template. Fork the Console template and run its setup app as described in Setup script install in install; account and password mechanics belong to Users and accounts in users.
- If the disk is encrypted, keep the LUKS passphrase or key file available. Auto-login and keyring limits are on Console desktop session in console-desktop.
- Have Steam credentials ready for the first launch; see Controllers and Steam in console.

## Power on and session

The machine boots through Plymouth into the console session. With auto-login on (the template default), the primary account is logged in without the greeter and gamescope starts Steam Big Picture Mode full screen. If auto-login is off, the Dux greeter appears and the console session is selectable. A machine that reaches a text login or no graphical session did not start the console session; inspect the journal and boot log from a TTY.

Session id, launch flags, auto-login fields, greeter and recovery behavior are on Console desktop session and Console desktop options in console-desktop.

## Connect to the network

NetworkManager is enabled. For the first boot, connect an Ethernet cable, then configure Wi-Fi on the Networking page as described in Networking in networking. The console has no desktop control center, so settings are reached through `nix-web-gui` on the LAN or through `nix-connect`.

Open `http://<console-address>:8787/` from a browser on a phone or another computer on the same network and sign in with a device account in the `wheel` group. Management defaults and security decisions are on [Console management](management.md).

## Adjust display and audio

Open the Display, Upscaling, Input and Audio pages from `nix-web-gui`. Display and upscaling options and defaults belong to Console desktop options in console-desktop and Graphics in graphics; HDR and VRR limits are on Console desktop session in console-desktop; audio settings belong to Audio in audio.

If the display is unreadable after a change, access the web GUI from another device on the LAN and revert the value, or edit the module from a TTY and apply a rebuild as described in Build and rebuild in cli.

## Pair a controller and sign in to Steam

After Big Picture starts, pair a controller and sign in to Steam as described in Controllers and Steam in console. Steam asks for an account on first launch and keeps its credentials in the user's home; the repository stores no Steam account.

## Rebuild an installed console

Apply configuration changes and manual rebuilds through the `ojuny` CLI; Build and rebuild in cli covers the switch and boot modes. Console management covers the settings backend rebuild integration.

## Recovery

Session exit codes, the recovery command, greeter behavior and the auto-login failure loop belong to Console desktop session in console-desktop; power defaults belong to Console desktop options in console-desktop. Casting receiver behavior when auto-login is off is on Controllers and Steam in console.

## Verify

- The machine reaches the Steam Big Picture session full screen without the greeter when auto-login is on.
- The primary account is the one written by the setup generator, and disabling auto-login shows the Dux greeter with the console session listed.
- A controller is seen by Steam Input and can navigate Big Picture.
- `http://<console-address>:8787/` opens from another device on the LAN and accepts a `wheel` account over PAM.
- A rebuild through `ojuny` succeeds on the installed system.
- A cast receiver started after the console account logs in opens playback and returns to Big Picture when it stops.

No recorded transcript of this first boot exists.

## Limits

- No hardware install or first boot is recorded; the steps and checks above are unverified.

Template limits are on [Console template](overview.md). Session, auto-login, display and text-entry limits are on Console desktop session in console-desktop; controller, casting and KDE Connect limits are on [Controllers and Steam](controllers-and-steam.md).

## Sources

- [Console user journey](https://github.com/ojuny-project/ojuny-console-template/blob/main/docs/console.md)
- [Sessions](https://github.com/ojuny-project/ojuny-console-template/blob/main/docs/sessions.md)
- [Remote management](https://github.com/ojuny-project/ojuny-console-template/blob/main/docs/management.md)
- [ojuny-console-template README](https://github.com/ojuny-project/ojuny-console-template#readme)
- [Setup script](https://github.com/ojuny-project/ojuny-console-template/blob/main/scripts/setup.sh)
- [Template check](https://github.com/ojuny-project/ojuny-console-template/blob/main/scripts/check-template.py)
- [Console session page](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/03-steam/01-steamsession.nix)
- [Console session backend](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/backend/03-steam/01-steamsession-backend.nix)
