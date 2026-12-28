# Console first boot

> Status: untested. This page describes the implemented configuration and the expected first power-on journey. No first boot or hardware install is recorded, and the template is not hardware-tested.

## What this covers

The first power-on after a console template install: the Boot path, auto-login and greeter, network access, display and audio adjustment, controller pairing, Steam sign-in, reaching the web settings GUI, recovery from a failed session, verification and limits. It does not cover installation itself, anti-cheat setup or the full settings reference. See [Console template](overview.md) for install and check details and [Console management](management.md) for the remote settings surface.

## Before first boot

- Installation must have come through an Ojuny template. On an existing NixOS machine, fork the Console template and run its setup app (`nix run .#setup`) after checking the fork with `nix run .#check` and `nix run .#check -- --system`. The setup app writes the hardware, account and host modules, defaults the hostname to the current host name, and offers a boot-mode rebuild.
- The setup account is written by `generate-user` with a hashed password and the default groups `networkmanager`, `wheel`, `video` and `input`. The implementation has no separate account-creation wizard on first boot.
- If the disk is encrypted, keep the LUKS passphrase or key file available. Auto-login does not unlock a LUKS volume, and a locked keyring may make Steam ask for a password on first use after a reboot.
- The repository stores no Steam account. Have Steam credentials ready to sign in on first launch.
- The template is `x86_64-linux` only.

## Power on and session

The machine boots through Plymouth into the console session. With auto-login on (the default), the primary account is logged in without the greeter and gamescope starts Steam Big Picture Mode full screen.

The session id is `ojuny-console`; its executable runs gamescope with Steam Big Picture and `-pipewire-dmabuf -gamepadui`. It is the default session and is always enabled. There is no desktop session to switch to and no console-session off switch on the Console page.

If auto-login is off, the Dux greeter appears and the console session is selectable. The auto-login account field on the Console page is empty by default, which uses `ojuny.primaryUser` from the Users page. Disabling auto-login restores the greeter. A machine that reaches a text login or no graphical session did not start the console session; inspect the journal and boot log from a TTY.

## Connect to the network

NetworkManager is enabled. For the first boot, connect an Ethernet cable, then configure Wi-Fi on the Networking page if needed. The console has no desktop control center, so settings are reached through `nix-web-gui` on the LAN or through `nix-connect`.

`nix-web-gui` listens on `0.0.0.0` port `8787`, opens the firewall port and allows remote access with `allowedGroups = [ "wheel" ]` by default. Open `http://<console-address>:8787/` from a browser on a phone or another computer on the same network and sign in with a device account in the `wheel` group over PAM. If the console is not on a trusted network, restrict the listener to `127.0.0.1` or close the firewall port, and put a TLS reverse proxy in front.

`nix-connect` is also enabled by default for LAN device discovery and management; `ncon` is its command-line client. See [Console management](management.md).

## Adjust display and audio

The console output goes through gamescope. Open the Display page from `nix-web-gui` to set HDR, VRR, resolution, refresh rate, framerate limit, fullscreen behaviour, orientation and rendering flags. The Upscaling page selects the scaler, filter (FSR, NIS, SGSR and others) and sharpness. The Input page sets touch mode, XKB layout and mouse sensitivity.

The Audio page configures PipeWire, sample rate, quantum and JACK compatibility. The console defaults to a 48000 Hz clock, 1024-frame quantum and JACK compatibility off. HDR and VRR depend on the TV, GPU, kernel and Mesa.

If the display is unreadable after a change, access the web GUI from another device on the LAN and revert the value, or edit the module from a TTY and apply with `sudo ojuny rebuild`.

## Pair a controller and sign in to Steam

1. Bluetooth is enabled and powered on at boot by default on the Bluetooth page. Connect the controller over USB, or enable Bluetooth and pair it.
2. Pair the controller in the Steam Big Picture settings, with the Bluetooth manager app in the Big Picture library, or with `bluetoothctl`. The Bluetooth manager app is added to Steam by default on the Non-Steam apps page.
3. Steam Input maps the controller for Big Picture and games. For an Xbox One or Xbox Series controller over Bluetooth, enable the Xbox wireless driver (xpadneo) on the Controllers page. Wired USB and most other controllers work without it.
4. Steam asks for an account on first launch. Sign in once; Steam keeps its credentials in the user's home.

The Controllers page also exposes Steam controller support, rumble attenuation, Steam Input on Wayland and extra udev rules. See [Controllers and Steam](controllers-and-steam.md).

## Rebuild an installed console

After changing a setting in `nix-web-gui`, the settings backend writes the flake and uses the configured rebuild command, which is `sudo ojuny rebuild`. Use the `ojuny` CLI for later manual rebuilds:

```sh
sudo ojuny rebuild          # build and switch the running system
sudo ojuny rebuild boot     # build and make the new generation the boot default
```

The setup app offers a boot-mode rebuild during installation; later changes use `sudo ojuny rebuild` or `sudo ojuny rebuild boot`. To check a fork before installing, run `nix run .#check` and optionally `nix run .#check -- --system`.

## Recovery

When gamescope or Steam exits with status 0, the session ends and the display manager returns. A non-zero exit runs `desktop.ojuny.console.session.recoveryCommand` if set on the Console page. With an empty command, the Dux greeter is started and the console session can be selected there.

A failing session with auto-login on can loop because auto-login immediately starts it again. Set a recovery command or disable auto-login before relying on recovery. The Console page controls both auto-login and the recovery command; it has no switch to disable the console session.

Casting receivers also depend on the console account session. With auto-login off, casting starts only after the console account logs in. The Power page defaults to no idle action and ignores the lid switch; adjust the idle and lid actions if the console should power down automatically.

## Verify

- The machine reaches the Steam Big Picture session full screen without the greeter when auto-login is on.
- The primary account is the one written by the setup generator, and disabling auto-login shows the Dux greeter with the console session listed.
- A controller is seen by Steam Input and can navigate Big Picture.
- `http://<console-address>:8787/` opens from another device on the LAN and accepts a `wheel` account over PAM.
- `sudo ojuny rebuild` succeeds on the installed system.
- A cast receiver started after the console account logs in opens playback and returns to Big Picture when it stops.

No recorded transcript of this first boot exists.

## Limits

- No hardware install or first boot has been recorded, and no version is tagged. Pin a commit.
- Auto-login logs the account in without the greeter, so physical access to the console starts the account session. It does not unlock LUKS or the keyring.
- The console has no desktop session and no multi-user console mode. There is no console-session off switch.
- The repository stores no Steam account and does not install games automatically.
- HDR, VRR, game compatibility and controller behavior depend on hardware and titles; Proton and anti-cheat results are not guaranteed.
- Text fields in a browser settings page need a keyboard from the controller or another device.
- Casting does not support certified Google Cast devices or DRM-protected content, and Miracast needs a Wi-Fi Direct adapter.
- The setup source contains a test-only `den` username branch that activates the temporary SSH test module. Do not use that name for a real account.
- The web GUI and `nix-connect` are enabled by default on the LAN. Restrict them when the network is not trusted.
- The flake is `x86_64-linux` only.

## Sources

- [Console user journey](https://github.com/ojuny-project/ojuny-console-template/blob/main/docs/console.md)
- [Sessions](https://github.com/ojuny-project/ojuny-console-template/blob/main/docs/sessions.md)
- [Remote management](https://github.com/ojuny-project/ojuny-console-template/blob/main/docs/management.md)
- [ojuny-console-template README](https://github.com/ojuny-project/ojuny-console-template#readme)
- [Setup script](https://github.com/ojuny-project/ojuny-console-template/blob/main/scripts/setup.sh)
- [Template check](https://github.com/ojuny-project/ojuny-console-template/blob/main/scripts/check-template.py)
- [Console session page](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/03-steam/01-steamsession.nix)
- [Console session backend](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/backend/03-steam/01-steamsession-backend.nix)
