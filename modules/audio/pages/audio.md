# Audio

> Status: implemented in the template modules and CLI; described from source and docs. No live audio session or hardware test is recorded for this manual page.

## What this covers

The Audio page: PipeWire enablement, sample rate, quantum, and JACK compatibility. It also covers the system sound theme and the Sounds page, the volume and media commands in `ojuny`, Console audio options, and audio troubleshooting. Persistent PipeWire settings live in the flake; runtime commands change the running session.

## Audio page and PipeWire

The desktop template page is `modules/02-core/12-audio.nix` in category `02-Core` with order 25. The Console template has the same page at `modules/02-core/09-audio.nix`. Both declare a thin `desktop-audio` module that imports the permanent `desktop-audio-backend`.

| Control | Option | Default | Notes |
| --- | --- | --- | --- |
| PipeWire audio | `ojuny.audio.enable` | on | Runs PipeWire with ALSA, PulseAudio, and WirePlumber compatibility. |
| Sample rate | `ojuny.audio.sampleRate` | `48000` | Choices are `44100`, `48000`, `88200`, and `96000`. |
| Quantum | `ojuny.audio.quantum` | `1024` | Range 32 to 2048 frames in steps of 32; lower values reduce latency. |
| JACK compatibility | `ojuny.audio.jack` | off | Shows while PipeWire audio is enabled. |

When enabled, the backend disables PulseAudio and configures PipeWire:

- `services.pipewire.enable`, `audio.enable`, `alsa.enable`, `alsa.support32Bit`, `pulse.enable`, and `wireplumber.enable` are enabled.
- A PipeWire drop-in named `10-ojuny-clock` sets `default.clock.rate` to the selected sample rate, `default.clock.allowed-rates` to that single rate, `default.clock.quantum` to the selected quantum, `min-quantum = 32`, and `max-quantum = 2048`.
- `security.rtkit.enable` is enabled for real-time scheduling.
- Packages include `alsa-utils`, `pavucontrol`, and `sound-theme-freedesktop`.

The two templates implement JACK compatibility differently. The desktop template installs the `pw-jack` wrapper package when the switch is on; run JACK applications with `pw-jack` and do not enable a separate `jackd` service. The Console template sets `services.pipewire.jack.enable` to the switch value, providing the PipeWire JACK emulation layer. Neither path expects a separate JACK daemon.

Changes to sample rate, quantum, or JACK support require saving and rebuilding:

```sh
sudo ojuny rebuild
```

Use `sudo ojuny rebuild boot` to make the new generation the default at the next boot instead.

## System sound theme and the Sounds page

The audio backend installs `sound-theme-freedesktop` and sets the system default `org.gnome.desktop.sound` values `theme-name = "freedesktop"` and `event-sounds = true` through a dconf user profile database. `programs.dconf.enable` is set as a default so the theme and its default name exist in the system profile. The freedesktop files resolve under `/run/current-system/sw/share/sounds`.

The **Sounds** page in category `03-Desktop` controls the Dux Modular Shell sound effects:

- **System sounds** (`desktop.ojuny.dux.settings.soundsEnabled`) is on by default. When off, event sound controls are hidden.
- **Use system sound theme** (`useSystemSoundTheme`) is off by default, so the shell plays its bundled cues. Turning it on selects the freedesktop theme installed by the audio backend.
- Individual cues default as follows: Login off, New notification on, Volume changed on, Plugged in on (needs a battery), and Mute during media playback on.
- An **Advanced audio** group defaults **Show virtual devices** off, **Audio visualizer** on, and **Volume step** to 5 (range 0 to 99). The **Media** group holds the raw lyrics provider list and **Scroll long titles** on.

The sound switches carry `applyCommand` entries such as `dms ipc call settings set useSystemSoundTheme %%val%%`, so with Apply changes immediately on they reach the running shell without waiting for a rebuild. The Nix file is still unchanged until Save, so the saved value persists only after Save and rebuild.

## Runtime volume and media controls

`ojuny sound` wraps WirePlumber's `wpctl`:

```sh
ojuny sound current
ojuny sound list
ojuny sound input <id>
ojuny sound output <id>
ojuny sound volume <value>
ojuny sound micvolume <value>
ojuny sound mute [on|off|toggle]
ojuny sound micmute [on|off|toggle]
```

`current` prints the default sink and source volume; `list` prints `wpctl status` with device ids; `input` and `output` set the default source and sink by id; `volume`, `micvolume`, `mute`, and `micmute` act on the default sink or source. A bare `ojuny sound` prints `current`.

`ojuny media` wraps `playerctl`:

```sh
ojuny media status
ojuny media play
ojuny media pause
ojuny media play-pause
ojuny media next
ojuny media previous
ojuny media stop
ojuny media volume <value>
```

`ojuny status` includes an audio summary, and `ojuny status --json` exposes `data.audio.volume` (the sink volume from 0 to 1) and `data.audio.muted` (boolean). Both are `null` when no sink is available.

All of these commands change the running session only. A reload, logout, or rebuild can discard the state, and none of them edits Nix files. Use the settings window or the flake for persistent values.

## Console audio

The Console template's Gamescope session exports two optional session variables from `desktop.ojuny.console.audio`:

| Option | Type | Default | Environment |
| --- | --- | --- | --- |
| `audio.sink` | null or string | `null` | `PULSE_SINK` |
| `audio.channelLayout` | null or string | `null` | `PULSE_CHANNEL_MAP` |

Setting a sink or channel layout fixes the output used by the console session. The Casting receiver pages run Spotify Connect through `librespot` and AirPlay audio through `shairport-sync`; both play through the user PipeWire instance and need no window. The Console template also provides the Audio page with the same PipeWire, sample rate, quantum, and JACK controls described above.

## Troubleshooting

Check the default devices and stream state:

```sh
ojuny sound current
ojuny sound list
ojuny status --json
ojuny service status pipewire
ojuny service status wireplumber
ojuny logs pipewire --since "10 min ago"
```

`ojuny service` and `ojuny logs` target user services unless run as root; add `--system` for a system-scope read check. `pavucontrol` is installed for per-application volume and routing not exposed by the simple `ojuny sound` commands.

If no sound plays, confirm PipeWire audio is enabled and the selected output is not muted, check the sample rate setting against the hardware, and verify the PipeWire and WirePlumber user services are running. If JACK applications fail, confirm the JACK compatibility switch is on and start the program through `pw-jack` on the desktop template. On the Console template, confirm the session's `PULSE_SINK` is not pointing at an absent device.

If the system sound theme is silent while bundled cues work, enable **Use system sound theme** on the Sounds page and confirm `sound-theme-freedesktop` is installed by the audio backend. If stuttering or crackling appears under load, raise the quantum or check PipeWire logs; lower quantum values trade latency for CPU and xrun risk.

## Limits

- `ojuny sound` exposes default-device volume and mute only. Per-application volume, routing, and profiles require `wpctl` or `pavucontrol`.
- Runtime volume, sink selection, and media state are not configuration; a reload or rebuild may discard them.
- The PipeWire clock configuration is baked into the system generation. Changing sample rate, quantum, or JACK support needs a rebuild and, for running applications, a shell or session restart.
- Lowering the quantum increases CPU use and xrun risk. Only the selected sample rate is listed in `default.clock.allowed-rates`, so clients negotiate around that single rate.
- The Sounds page switch chooses between the shell's bundled cues and the freedesktop system theme; there is no arbitrary sound theme picker in this module.
- JACK compatibility is provided through PipeWire. A separate `jackd` service is not supported by these modules.
- Hardware audio, Bluetooth headsets, HDMI/DisplayPort audio, and gaming latency are not tested by this manual page. No disk or memory use is measured.

## Sources

- [Template Audio page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/02-core/12-audio.nix)
- [Template audio backend](https://github.com/ojuny-project/ojuny-template/blob/main/modules/backend/02-core/12-audio-backend.nix)
- [Template Sounds page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/03-desktop/10-sounds.nix)
- [Console Audio page](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/02-core/09-audio.nix)
- [Console audio backend](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/backend/02-core/12-audio-backend.nix)
- [Console desktop audio options](https://github.com/ojuny-project/ojuny-console-desktop/blob/main/docs/options.md)
- [Console template console journey](https://github.com/ojuny-project/ojuny-console-template/blob/main/docs/console.md)
- [ojuny CLI user guide](https://github.com/ojuny-project/ojuny-cli/blob/main/docs/user.md)
- [ojuny CLI reference](https://github.com/ojuny-project/ojuny-cli/blob/main/docs/cli-reference.md)
- [ojuny sound handler](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-cli/lib/subtrees/sound.sh)
- [ojuny media handler](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-cli/lib/subtrees/media.sh)
