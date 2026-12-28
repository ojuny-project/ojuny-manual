# Controllers and Steam

> Status: the console session, controllers, display, upscaling, input, compatibility, capture, application, casting and phone-connect pages are implemented. The template is not hardware-tested, and HDR, VRR, controllers, casting and game compatibility depend on the hardware, display or title.

## What this covers

The console session and Steam Big Picture path, controller pairing and drivers, gamescope display and input controls, upscaling, Proton compatibility tools, the replay buffer, non-Steam and web applications, casting receivers and KDE Connect phone pairing. It does not cover anti-cheat, remote management or the first-boot sequence; those have separate pages.

## Console session and Steam

The console session is always enabled and is the default session. `ojuny-console-session` starts:

```text
gamescope --steam -f <display flags> -- steam -steamos -pipewire-dmabuf -gamepadui
```

The session id is `ojuny-console`, registered at `/run/current-system/sw/share/wayland-sessions/ojuny-console.desktop`. The Console page controls auto-login and the non-zero-exit recovery command, not a session off switch. Auto-login is on by default and logs the primary account in without the greeter; an empty account field uses `ojuny.primaryUser`. Disabling auto-login leaves the Dux greeter, where the console session is selectable. A non-zero exit from gamescope or Steam runs the recovery command when set, or returns to the greeter when empty. Status 0 ends the session and returns to the display manager.

There is no desktop target session. `programs.steam.gamescopeSession` is refused by an assertion because it writes `steam.desktop` and claims the `steam` session id. `forceWindowsFullscreen` is on by default, and Chromium web apps also start with `--start-fullscreen`.

Steam is installed from nixpkgs and asks for an account on first launch. The repository stores no Steam account; Steam keeps its credentials in the user's home.

## Controllers

The Controllers page owns `hardware.steam-hardware`, xpadneo, Steam Input on Wayland and extra udev rules.

| Control | Default | Behavior |
| --- | --- | --- |
| Steam controller support | on | Installs the Steam hardware udev rules and enables controller input in Steam. |
| Xbox wireless driver | off | Installs xpadneo for Xbox One and Xbox Series controllers over Bluetooth. Wired USB and most other controllers work without it. |
| Rumble attenuation | 0% | Visible with xpadneo; 0 keeps full rumble and 100 disables it. |
| Steam Input on Wayland | off | Loads the extest library so Steam Input translates X11 input events to uinput events on Wayland. Enable it when controller input does not reach normal applications. |
| Extra udev rules | empty | Advanced raw rules for controller workarounds. |

Bluetooth is enabled and powered on at boot by default on the Bluetooth page. Pair a controller over USB or Bluetooth in Steam Big Picture settings, with the Bluetooth manager app in the Big Picture library, or with `bluetoothctl`. An Xbox controller paired over Bluetooth needs xpadneo and a working Bluetooth adapter.

## Display

The Display page passes gamescope flags for the console session.

- TV output: HDR (`--hdr-enabled`, off by default) and VRR (`--adaptive-sync`, off by default).
- HDR group, visible when HDR is on: inverse tone mapping (`--hdr-itm-enabled`, off), SDR gamut wideness (0.0 to 1.0, default 1.0), SDR content nits (default 400), ITM SDR nits (default 100) and ITM target nits (default 1000).
- Resolution: width and height in pixels, both default 0 to use the display mode; refresh rate in Hz, default 0 to use the display mode.
- Rendering: framerate limit in fps (0 disables), fullscreen all windows (on), immediate flips (off, may tear), force composition (off) and orientation (normal, left, right or upside down).

HDR and VRR require support from the GPU, kernel, Mesa and display.

## Upscaling

The Upscaling page passes gamescope scaler and filter options.

- Scaler (`-S`): auto, integer, fit, fill or stretch. Auto keeps the gamescope default.
- Filter (`-F`): linear, nearest, fsr, nis, pixel or sgsr. `fsr` selects AMD FidelityFX Super Resolution 1.0, `nis` selects NVIDIA Image Scaling and `sgsr` selects Snapdragon Game Super Resolution.
- Sharpness: 0 to 20, where 0 is maximum sharpness, 20 is minimum and 2 is the gamescope default. Used by FSR, NIS and SGSR.

## Input

The Input page controls gamescope touch, keyboard and mouse behaviour.

- Touch mode (`--default-touch-mode`): passthrough, hover, left, right or middle. Passthrough sends touch events to the application and matches the SteamOS session default; left turns a touch into a left click; hover moves the pointer without clicking.
- Keyboard: XKB layout, variant, options, model and rules. Layout accepts comma-separated codes such as `us,de`.
- Mouse: sensitivity (`-s`, 0.1 to 10.0, default 1.0) and force grab cursor (off, always uses relative mouse mode).

## Compatibility and network

The Compatibility page selects extra Steam Play tools and game performance options.

| Control | Default | Behavior |
| --- | --- | --- |
| Proton GE | on | Adds the community Proton GE build to Steam Play; select it per game under Properties and Compatibility. |
| Proton-CachyOS | off | Adds the prebuilt Proton-CachyOS build. |
| DXVK-Sarek | off | Adds DW-Proton with DXVK-Sarek for Vulkan 1.1 and 1.2 GPUs such as legacy cards. |
| GameMode | on | Lets games request a temporary performance profile for CPU governor, niceness and IO priority. |
| Remote Play firewall | off | Opens the Steam Remote Play ports on the local network. |
| LAN game transfers | on | Allows Steam to copy game downloads between PCs on the local network. |
| Dedicated server firewall | off | Advanced; opens ports for hosted game servers. |

Compatibility results vary by title. The template does not install any Windows game runtime outside Steam; the Proton tools are selected per game in Steam.

## Capture

The Capture page configures the replay buffer, screenshots and the save location.

- Replay buffer: on by default. It runs `gpu-screen-recorder` as a user service in the console session with a rolling buffer.
- Buffer length: 15 to 600 seconds, default 60.
- Save directory: empty uses `~/Videos/ojuny-console`; relative paths are under the primary user's home.
- `ojuny-console-save-replay` saves the current buffer as `ojuny-replay-<timestamp>.mp4` and sends a notification. Bind it to a controller button in Steam Input.
- `ojuny-console-screenshot` saves a PNG screenshot to the same directory. The page also installs `wl-clipboard`.

Pointing the save directory at a network mount on the Mounts page stores captures off the console.

## Non-Steam apps

The Non-Steam apps page installs apps system-wide and adds them to Steam as non-Steam games. Cover art is generated from their icons when available, with a monogram fallback for apps without an icon.

| App | Default | Notes |
| --- | --- | --- |
| Vesktop | on | Discord client; runs controller-to-desktop input translation while focused. |
| RetroArch | off | Emulation frontend; keeps direct gamepad input. |
| Moonlight | off | Game streaming client; keeps direct gamepad input. |
| osu!lazer | off | Rhythm game; keeps direct gamepad input. |
| PrismLauncher | off | Minecraft launcher; keeps direct gamepad input. |
| Flatpak | off | Enables Flatpak, installs Bazaar and adds Bazaar and installed Flatpaks to Steam, updating live while Steam is running. Bazaar runs controller-to-desktop translation while focused. |
| Bluetooth manager | on | Adds Blueman to Steam as a non-Steam game for pairing controllers and devices; runs controller-to-desktop translation while focused. |

KDE Connect is also added to Big Picture while the Phone connect page has KDE Connect enabled.

Controller-to-desktop translation runs `ojuny-console-gamepad-desktop` only while the application window is focused, using gamescope's focused window atom and `_NET_WM_PID`, and ignores touchscreen devices. Binds: right stick moves the pointer, left stick scrolls, left trigger clicks left, right trigger clicks right, left and right bumper send back and forward, d-pad sends arrow keys, X sends Tab, A sends Enter, B sends Escape and Y opens the Steam on-screen keyboard. External applications run fullscreen inside the gamescope session.

## Web apps

The Web apps page installs Chromium-based web applications as desktop entries, keyed by id with enable, name, URL and optional icon. YouTube is enabled by default. The page's Home Manager module builds the entries; a console backend adds each enabled app to Steam with generated cover art.

Each web app starts Chromium with `--start-fullscreen` inside the gamescope session and runs controller-to-desktop translation while its window is focused, using the same binds as the non-Steam applications. Entering text in a browser settings page needs a keyboard from the controller or another device.

## Casting receiver

The Casting receiver page runs always-on receivers while the console account session is running, which auto-login provides by default. The friendly name defaults to the hostname. A sender that starts a cast opens playback in the console session; when the cast stops, the console returns to Steam Big Picture.

| Receiver | Default | Behavior |
| --- | --- | --- |
| Casting receiver | on | Master switch for the receiver services and firewall ports. |
| AirPlay | on | UxPlay video, audio and screen mirroring, including HLS for the YouTube iOS app. |
| Android YouTube | on | DIAL server and YouTube Lounge API receiver so the stock Android YouTube app lists the console like a smart TV. |
| Spotify Connect | on | librespot playback through PipeWire; needs no window. |
| AirPlay audio | on | shairport-sync playback through PipeWire; needs no window. |
| Miracast | off | miraclecast screen mirroring; requires a Wi-Fi Direct capable adapter and the Miracast interface setting. Enabling it marks that interface unmanaged by NetworkManager, checks P2P support and starts `miracle-wifid` and `miracle-sinkctl`. |

The receivers use Avahi publishing and open their firewall ports while enabled: TCP 7000 to 7002, 5000, 8099 and 4070, and UDP 7000 to 7002, 6001 to 6011 and 1900. With auto-login off, casting starts only after the console account logs in. The Android YouTube DIAL receiver depends on YouTube's Lounge API and is not a certified Google Cast receiver. Certified Cast apps that require device certificates, such as Netflix, and DRM-protected content are not supported.

## Phone connect

The Phone connect page installs the KDE Connect daemon and pairing app, opens the KDE Connect ports and runs the daemon on gamescope's Xwayland display.

- KDE Connect: on by default. Installs the daemon and adds the KDE Connect pairing app to the Big Picture library while enabled.
- Open firewall: on by default. Opens UDP and TCP ports 1714 to 1764.
- The daemon runs with `QT_QPA_PLATFORM=xcb` on the display exported by the running Steam process, so phone remote input is injected through XTest and can control Big Picture and games.
- Turn KDE Connect off to disable the daemon and its firewall ports. Remote input covers gamescope's Xwayland display; native Wayland applications outside it are not covered.

## Limits

- HDR, VRR, upscaling filters and frame pacing depend on the GPU, kernel, Mesa and display.
- Game compatibility varies by title; Proton and anti-cheat results are not guaranteed.
- Steam is required for the primary experience and no DRM circumvention is provided. No Steam account or game installation is provisioned by the template.
- KDE Connect remote input is scoped to gamescope's Xwayland display and does not cover native Wayland applications outside it.
- Casting receivers do not support certified Google Cast device certificates or DRM-protected content. Miracast needs a Wi-Fi Direct adapter.
- Controller-to-desktop translation only injects input while the matching application window is focused, and text fields still need a keyboard.
- No desktop session or multi-user console mode exists; the template is not hardware-tested.

## Sources

- [ojuny-console-template README](https://github.com/ojuny-project/ojuny-console-template#readme)
- [Console user journey](https://github.com/ojuny-project/ojuny-console-template/blob/main/docs/console.md)
- [Sessions](https://github.com/ojuny-project/ojuny-console-template/blob/main/docs/sessions.md)
- [Controllers module](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/02-core/03-controllers.nix)
- [Display module](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/02-core/01-display.nix)
- [Upscaling module](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/02-core/10-upscaling.nix)
- [Compatibility module](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/03-steam/02-compattools.nix)
- [Capture module](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/03-steam/03-capture.nix)
- [Non-Steam applications](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/04-applications/03-nonsteam.nix)
- [Casting receiver](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/04-applications/04-casting.nix)
- [Phone connect](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/04-applications/05-kdeconnect.nix)
