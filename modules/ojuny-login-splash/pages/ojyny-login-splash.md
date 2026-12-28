# Ojuny Login Splash

> Status: implemented. The repository records local tests passing against commit `01f6cf8` on 2026-11-13, covering the rendered splash, fade flags, tips and the `--quit` path.

## What this covers

`ojuny-login-splash` is a small Wayland client that draws a full-screen overlay with the Ojuny logo and `Welcome to Ojuny` while mango and dms start. It exits on a timer, on Esc, or when another process sends `--quit`.

This page covers the command line flags, animation and fade modes, the Home Manager and NixOS modules, the user service, asset generation and tips, rendering and performance behavior, and the current limits.

## Requirements

- A Wayland compositor implementing `zwlr_layer_shell_v1`. Mango qualifies.
- `wl_shm` for the first frame and for the fallback when EGL is unavailable.
- Mesa EGL and GLES2 for the animated frames. Hardware drivers are used when available; llvmpipe is the software path.
- A systemd user session when running through the service.
- A shared `XDG_RUNTIME_DIR` between the splash and `--quit`.

## Running

For a checkout, build and run:

```sh
nix build
./result/bin/ojuny-login-splash --seconds 5
```

The flake also exposes a default app, so a temporary run is:

```sh
nix run github:ojuny-project/ojuny-login-splash -- --seconds 5
```

For a desktop session, enable the module in the Ojuny template or in a Home Manager configuration and apply the change with `sudo ojuny rebuild`.

## Command line flags

```text
ojuny-login-splash [options]

  --seconds N   exit after N seconds
  --fade N      fade and grow over N seconds instead of rotating
  --fade-in N   asset fade-in over N seconds (default 0.3)
  --fade-out N  fade out over N seconds before the timer exits (default 0.3)
  --quit        stop all running instances
  --help        show help
  --version     show the version
```

`--seconds` and `--fade-in` and `--fade-out` accept zero. `--fade` requires a positive number. Negative, non-numeric or unknown arguments print usage to standard error and exit with code 2. `--help` and `--version` exit 0.

## Animation and fade behavior

The default rotation animation moves the logo by 60 degrees over 0.7 seconds with smoothstep easing, holds for 0.3 seconds, then starts the next 60 degree step. The logo and text fade in over `--fade-in`, default 0.3 seconds. A timed exit fades the assets and background out over `--fade-out`, default 0.3 seconds.

`--fade N` disables rotation. The logo and text fade from alpha 0 to 1 and grow from scale 0.85 to 1.0 over N seconds, and the final frame is kept. `--fade-in` and `--fade-out` work in both rotation and fade modes. Set either to 0 to disable it.

Esc and `--quit` exit immediately; the timed fade-out does not delay them. The background fade uses the alpha channel of the EGL buffer. When the driver does not provide an alpha config, the background stays opaque while the assets still fade.

Frames are paced by `wl_surface.frame` callbacks at the output refresh rate. There is no fixed frame rate. The animation clock is `CLOCK_MONOTONIC`, and a missed frame drops rather than slowing the animation.

## Quitting instances

`--quit` scans `$XDG_RUNTIME_DIR/ojuny-login-splash/*.sock` for running splash instances, sends a single `q` byte to each socket, removes sockets that refuse the connection, and exits. If the runtime directory does not exist it exits successfully; if it cannot be opened it prints an error and exits 1.

Each running instance creates `$XDG_RUNTIME_DIR/ojuny-login-splash/<pid>.sock` with mode 0600. If `XDG_RUNTIME_DIR` is unset, the code falls back to `/tmp/ojuny-login-splash-<uid>`. `--quit` must run with the same runtime directory as the service.

Esc is read from an exclusive layer-surface keyboard grab. It exits when the compositor delivers key code 1 in the pressed state.

## Home Manager and NixOS modules

The flake exposes `homeManagerModules.default`, `nixosModules.default` and `nixosModules.ojuny-login-splash`. Both modules declare the same `services.ojuny-login-splash` options and create a user service. The Home Manager module adds helper packages to `home.packages`; the NixOS module adds them to `environment.systemPackages`.

```nix
{
  imports = [ inputs.ojuny-login-splash.homeManagerModules.default ];

  services.ojuny-login-splash.enable = true;
  services.ojuny-login-splash.seconds = 10;
  services.ojuny-login-splash.showOnRebuild = false;
  services.ojuny-login-splash.fadeIn = 0.3;
  services.ojuny-login-splash.fadeOut = 0.3;
  # services.ojuny-login-splash.fade = 2.5;
}
```

Options:

| Option | Type and default | Meaning |
| --- | --- | --- |
| `enable` | bool, off | Enable the splash service and helper commands. |
| `package` | package, flake default | Package providing `ojuny-login-splash`. |
| `seconds` | float or null, `10.0` | Timed exit in seconds. Null waits for Esc or `--quit`. |
| `showOnRebuild` | bool, `false` | Start on every service start including rebuilds. When false, start once per boot or login. |
| `fade` | float or null, `null` | Fade and grow duration in seconds instead of rotating. |
| `fadeIn` | float, `0.3` | Asset fade-in duration. Zero disables it. |
| `fadeOut` | float, `0.3` | Asset and background fade-out before a timed exit. Zero disables it. |
| `sessionTarget` | string, `mango-session.target` | Systemd user target that starts the splash. |

The helper commands are `ojuny-login-splash-start`, which removes the per-user started marker and starts `ojuny-login-splash.service`, and `ojuny-login-splash-stop`, which stops the service. The Ojuny update integration uses these helpers as its splash start and end commands.

## Session service

Both modules create `systemd.user.services.ojuny-login-splash`:

- Wanted by and part of `sessionTarget`, default `mango-session.target`.
- Ordered after `graphical-session-pre.target` and before `xdg-desktop-autostart.target`.
- `Type=exec`, `Restart=no`, `TimeoutStopSec=1`.
- `ExecStop` runs `ojuny-login-splash --quit`.
- `ExecStart` passes `--seconds` when the option is not null, `--fade` when set, and always passes `--fade-in` and `--fade-out`.

When `showOnRebuild` is false, the unit has `ConditionPathExists=!%t/ojuny-login-splash.started` and `ExecStartPre` touches that marker. This makes it start once per boot or login. When `showOnRebuild` is true, `ExecStart` runs the `ojuny-login-splash-run` wrapper. That wrapper creates the marker and uses the configured seconds on the first start, or 10 seconds when the marker already exists.

No mango `exec_once` entry is needed. If mango has `layer_animations=1`, disable layer animation, blur and shadow for the splash namespace:

```text
layerrule=noanim:1,noblur:1,noshadow:1,layer_name:ojuny-login-splash
```

## Assets and tips

Assets are generated at build time as raw RGBA files in the asset directory compiled into the binary. There is no runtime image decoding and no font stack. The generated files are `meta`, `logo.rgba`, `text.rgba`, and optional `tips.meta` and `tip-<n>.rgba` files.

Defaults:

- Background `#242424`
- Foreground `#d5c4a1`
- Logo source colors unchanged
- Font DejaVu Sans 32px
- Logo content 512px with a 22 percent transparent border
- Text gap 32px
- Text `Welcome to Ojuny`
- Tip font 18px, tip color `#a89984`, tip gap 10px
- No tips by default

The logo border keeps rotated content from clipping. The layout follows the Plymouth theme: the logo center is at `(W/2, H/2)`, the text top is at `H/2 + 256 + 32`, and the background covers the full output. The buffer scale follows the output scale so the logo keeps its physical size on HiDPI outputs.

Tips are added through the asset derivation or a tips file:

```nix
tips = [
  "Press Super+Return to open a terminal."
  "Super+R reloads the mango configuration."
];
tipForeground = config.lib.stylix.colors.base04;
```

One tip is chosen at random per splash instance. Blank lines and lines starting with `#` are ignored when reading a tips file. In `ojuny-desktop`, set `desktop.ojuny.splash.tips`; the template settings page exposes it as an editable list.

To match Stylix colors, override the assets and package:

```nix
services.ojuny-login-splash.package =
  pkgs.callPackage "${inputs.ojuny-login-splash}/nix/package.nix" {
    assets = pkgs.callPackage "${inputs.ojuny-login-splash}/nix/assets.nix" {
      background = config.lib.stylix.colors.base00;
      foreground = config.lib.stylix.colors.base05;
      targetFills = [
        config.lib.stylix.colors.base03
        config.lib.stylix.colors.base08
        config.lib.stylix.colors.base0D
        config.lib.stylix.colors.base0A
      ];
    };
  };
```

The asset derivation accepts `logoSrc`, `background`, `foreground`, `sourceFills`, `targetFills`, `font`, `fontSize`, `text`, `borderPercent`, `textGap`, `tips`, `tipsFile`, `tipForeground`, `tipFontSize` and `tipGap`. `scripts/gen-assets.py` renders the files with Pillow and numpy.

For local development:

```sh
nix develop
make assets
make
make test
```

`make assets` needs `DEJAVU_FONT`, which the devshell sets, and writes to `build/assets` by default. Set `TIPS_FILE=/path/to/tips.txt` to render local tips. `make integration` needs a headless compositor and the devshell tools.

## Rendering and startup

The splash is a single-threaded Wayland client with one process per session and one layer surface per output. Startup parses arguments, loads assets, opens its runtime socket, connects to Wayland, binds `wl_compositor`, `wl_shm`, `wl_seat`, `wl_output` and `zwlr_layer_shell_v1`, and creates one `zwlr_layer_surface_v1` per output.

The layer surface uses:

- Overlay layer and namespace `ojuny-login-splash`
- Anchors on all four edges, size `0, 0` so the compositor assigns the output size
- Exclusive zone `-1`, so it extends over panels and layer surfaces
- Exclusive keyboard interactivity
- An opaque region covering the full logical surface
- The default full input region, so pointer input is consumed

The first frame is a `wl_shm` `XRGB8888` buffer sized for the output scale. It is committed as soon as the surface is configured and does not wait for EGL. In rotation mode it already contains the logo at angle 0 and the text. If EGL initializes, the client draws the first EGL frame and enters the event loop. If EGL cannot initialize, the static shm frame remains and Esc, `--seconds` and `--quit` still work.

EGL, GLES2 and wayland-egl are loaded with `dlopen`. The renderer uses one EGL display, config and context, one `wl_egl_window` per output, two textures for the logo and text, and one GLES2 program. It calls `eglSwapInterval(display, 0)` to avoid a second vsync. The logo quad is rotated on the CPU; the text quad is scaled around its center.

## Performance

The documented budget is under 30ms from process start to Wayland connect, under 100ms from connect to the first shm frame, and under 300ms from the first shm frame to the first EGL frame on old software rendering. Steady state is one clear and two textured quads per frame, paced by frame callbacks.

The animation is time-based, so a missed frame drops instead of slowing it down. The steady draw path has no allocations, toolkit or event loop library. The first shm frame uses one full-size buffer until the first EGL frame is shown, about 33MB temporarily at 4K. The 512px logo with its border is about 2MB. EGL startup on llvmpipe can take a few hundred milliseconds on old hardware, which delays only the animation.

The splash logs first shm and first EGL frame timings. Run with `--seconds 3` and read journal or stderr. To exercise the software path:

```sh
LIBGL_ALWAYS_SOFTWARE=1 ./result/bin/ojuny-login-splash --seconds 3
```

Mesa tries hardware drivers and falls back to llvmpipe; the app does not branch on the renderer.

## Limits

- Wayland only. It requires `zwlr_layer_shell_v1`.
- Without Mesa EGL the animation is unavailable; the static shm frame remains.
- Esc requires the compositor to grant exclusive keyboard focus to the layer surface.
- `--quit` must use the same `XDG_RUNTIME_DIR` as the running instance.
- Background fade needs an EGL buffer alpha configuration; without it the background stays opaque while assets fade.
- There is no cursor hiding.
- `--fade` must be positive; timed exit fade-out is skipped for Esc and `--quit` by design.
- The recorded test run is local to the repository and covers one machine; no broad hardware matrix is recorded.

## Sources

- [ojuny-login-splash README](https://github.com/ojuny-project/ojuny-login-splash#readme)
- [Architecture](https://github.com/ojuny-project/ojuny-login-splash/blob/main/docs/architecture.md)
- [Performance](https://github.com/ojuny-project/ojuny-login-splash/blob/main/docs/performance.md)
- [Command line parsing](https://github.com/ojuny-project/ojuny-login-splash/blob/main/src/args.c)
- [Renderer and display](https://github.com/ojuny-project/ojuny-login-splash/tree/main/src)
- [Home Manager module](https://github.com/ojuny-project/ojuny-login-splash/blob/main/nix/module.nix)
- [NixOS module](https://github.com/ojuny-project/ojuny-login-splash/blob/main/nix/nixos.nix)
- [Asset derivation](https://github.com/ojuny-project/ojuny-login-splash/blob/main/nix/assets.nix)
- [Local test record](https://github.com/ojuny-project/ojuny-login-splash/blob/main/tests.log)
