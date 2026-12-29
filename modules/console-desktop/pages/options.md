# Console desktop options

> Status: implemented, not hardware-tested. Defaults are taken from `lib/ojuny-options.nix` and `docs/options.md` in `ojuny-console-desktop`.

## What this covers

Every option in the `desktop.ojuny.console.*` surface shared by the NixOS and Home Manager modules, with its default and the Gamescope or Steam argument it produces. It records the flags rather than the hardware results; session behavior, ownership and hardware limits are under [Console desktop session](session.md).

## Session

| Option | Type | Default | Meaning |
| --- | --- | --- | --- |
| `enable` | bool | `false` | Install the console session layer. |
| `session.name` | string | `"ojuny-console"` | Wayland session id and desktop file name. See the session page for the reserved `steam` id. |
| `session.steamArgs` | list of string | `[ "-steamos" "-pipewire-dmabuf" "-gamepadui" ]` | Arguments passed to Steam. |
| `session.extraGamescopeArgs` | list of string | `[ ]` | Extra Gamescope arguments appended after the typed flags. |
| `session.recoveryCommand` | string | `""` | Command run when the gaming session exits non-zero. Empty leaves recovery to the display manager. |
| `autoLogin.enable` | bool | `false` | Enable display manager auto-login. NixOS only. |
| `autoLogin.user` | null or string | `null` | Account used for auto-login. NixOS only. |

The session file, assertions and auto-login behavior are described under [Console desktop session](session.md).

## Steam

| Option | Type | Default | Meaning |
| --- | --- | --- | --- |
| `steam.package` | null or package | `null` | Steam package. Null uses `pkgs.steam`. |
| `steam.extraArgs` | list of string | `[ ]` | Extra Steam arguments appended to `session.steamArgs`. |
| `steam.extraCompatPackages` | list of package | `[ ]` | Additional compatibility tools. NixOS only. |
| `steam.remotePlay` | bool | `false` | Open the Steam Remote Play firewall ports. |

The NixOS module enables Steam with the chosen package, the extra compatibility tools, the Remote Play firewall switch, `hardware.steam-hardware` from `input.steamHardware`, `programs.steam.extest` on x86_64 when `input.extest` is on, and sets `NIXOS_OZONE_WL=1` as a default session variable.

## Display

The wrapper builds Gamescope arguments from these options. A flag appears only when its value differs from the default, except `--steam`, `-f` and `--default-touch-mode`, which are always present.

| Option | Type | Default | Gamescope flag |
| --- | --- | --- | --- |
| `display.hdr` | bool | `false` | `--hdr-enabled` |
| `display.vrr` | bool | `false` | `--adaptive-sync` |
| `display.hdrItmEnabled` | bool | `false` | `--hdr-itm-enabled` |
| `display.sdrGamutWideness` | float | `1.0` | `--sdr-gamut-wideness` when not `1.0` |
| `display.hdrSdrContentNits` | int | `400` | `--hdr-sdr-content-nits` when not `400` |
| `display.hdrItmSdrNits` | int | `100` | `--hdr-itm-sdr-nits` when not `100` |
| `display.hdrItmTargetNits` | int | `1000` | `--hdr-itm-target-nits` when not `1000` |
| `display.width` | int | `0` | `-W` when greater than zero; zero uses the display mode |
| `display.height` | int | `0` | `-H` when greater than zero; zero uses the display mode |
| `display.refresh` | int | `0` | `-r` when greater than zero; zero uses the display mode |
| `display.scaler` | enum | `"auto"` | `-S` when not `auto` |
| `display.filter` | enum | `"linear"` | `-F` when not `linear` |
| `display.sharpness` | int | `2` | `--sharpness` when not `2` |
| `display.framerateLimit` | int | `0` | `--framerate-limit` when greater than zero |
| `display.forceWindowsFullscreen` | bool | `true` | `--force-windows-fullscreen` |
| `display.immediateFlips` | bool | `false` | `--immediate-flips` |
| `display.forceComposition` | bool | `false` | `--force-composition` |
| `display.forceOrientation` | enum | `"normal"` | `--force-orientation` when not `normal` |

HDR, VRR, inverse tone mapping and gamut widening are passed to Gamescope. `display.forceWindowsFullscreen` makes web apps and external applications fill the output without their own fullscreen switch. The options cannot make unsupported hardware or modes work; hardware dependencies are under [Console desktop session](session.md). `session.extraGamescopeArgs` remains the raw fallback for flags the typed surface does not carry.

## Audio

| Option | Type | Default | Meaning |
| --- | --- | --- | --- |
| `audio.sink` | null or string | `null` | Exported to the session as `PULSE_SINK`. |
| `audio.channelLayout` | null or string | `null` | Exported to the session as `PULSE_CHANNEL_MAP`. |

## Input

| Option | Type | Default | Meaning |
| --- | --- | --- | --- |
| `input.steamHardware` | bool | `true` | Enable `hardware.steam-hardware`. NixOS only. |
| `input.extraUdevRules` | lines | `""` | Additional udev rules. NixOS only. |
| `input.touchMode` | enum | `"passthrough"` | Add `--default-touch-mode`. Choices are `hover` (0), `left` (1), `right` (2), `middle` (3) and `passthrough` (4). |
| `input.xkb.layout` | string | `"us"` | Export `XKB_DEFAULT_LAYOUT`. |
| `input.xkb.variant` | string | `""` | Export `XKB_DEFAULT_VARIANT` when non-empty. |
| `input.xkb.model` | string | `""` | Export `XKB_DEFAULT_MODEL` when non-empty. |
| `input.xkb.options` | string | `""` | Export `XKB_DEFAULT_OPTIONS` when non-empty. |
| `input.xkb.rules` | string | `""` | Export `XKB_DEFAULT_RULES` when non-empty. |
| `input.mouseSensitivity` | float | `1.0` | Add `-s` when not `1.0`. |
| `input.forceGrabCursor` | bool | `false` | Add `--force-grab-cursor`. |
| `input.extest` | bool | `false` | Enable `programs.steam.extest` on x86_64. NixOS only. |

The XKB values are exported into the session environment before Gamescope and Steam start. The touch mode number is always passed as `--default-touch-mode`.

## Power

Power options are NixOS only and are ignored by the Home Manager module.

| Option | Type | Default | Meaning |
| --- | --- | --- | --- |
| `power.idleAction` | null or enum | `"ignore"` | Logind idle action. |
| `power.idleDelay` | int | `300` | Seconds before the idle action runs. |
| `power.lidSwitch` | enum | `"ignore"` | Logind lid switch action. |

## NixOS-only options

The Home Manager module ignores these options: `autoLogin.*`, `power.*`, `steam.extraCompatPackages`, `input.steamHardware`, `input.extraUdevRules` and `input.extest`. The Home Manager session entry limitation is described under `Configuration` in `ojuny-desktop`.

## Limits

- The options only render configuration and command arguments. Unsupported hardware or modes do not work through an option; hardware dependencies are under [Console desktop session](session.md).
- Values changed in the running session do not survive without the matching Nix change. Persistent values belong in the template modules and a rebuild; rebuild modes are owned by the Build and rebuild page in the cli module.

## Related pages

- [Console desktop session](session.md)

## Sources

- [Console desktop options](https://github.com/ojuny-project/ojuny-console-desktop/blob/main/docs/options.md)
- [Console desktop README](https://github.com/ojuny-project/ojuny-console-desktop#readme)
- [Session configuration source](https://github.com/ojuny-project/ojuny-console-desktop/blob/main/lib/session-config.nix)
