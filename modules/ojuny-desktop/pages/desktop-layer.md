# Desktop layer

> Status: implemented as a generator, untested end to end. Describes `ojuny-desktop` at commit `34462aa` and the template desktop modules. No install, build or session is recorded in the manual as tested.

## What this covers

How the desktop layer turns Nix options into MangoWM and Dux Modular Shell configuration, where that control stops, and what the layer does and does not own. Individual options are listed in the repository reference; the settings menu and the running surfaces are described in [Configuration](configuration.md) and [Surfaces](surfaces.md). This page is the architecture view.

## Claim

The desktop layer is a generator, not a fork. It renders the native configuration of MangoWM and Dux Modular Shell from one option tree under `desktop.ojuny.*`, then links the generated files into the paths both programs already read. A desktop change is therefore a Nix change: it is reviewed, built and activated like any other part of the system. The layer consumes upstream MangoWM and Dux Modular Shell, adds Ojuny defaults and integration, and does not maintain downstream forks of either program.

## Mechanism

The shared option definitions live in `lib/ojuny-options.nix` and are imported by both the NixOS and Home Manager modules, so both entry points accept the same tree. `lib/mk-config.nix` turns those values into the output documents: `mangoToml`, `duxJson`, the clipboard settings, the keybind cheatsheet and the plugin settings. Two helpers do the rendering: `lib/to-toml.nix` writes ordered TOML for the Mango schema, and `lib/to-binds.nix` converts bind groups into both TOML bind tables and cheatsheet JSON.

`lib/mk-ojuny.nix` builds the store paths and returns the values the modules consume: `mangoConfigFile`, `duxConfigDir`, `configLinks` and the wrapper derivations. The generated Mango file is a stable link at `~/.config/mango/ojuny.toml`, and the wrapper launches Mango with `-c` against it. The link sits beside any user-owned `config.toml` or `config.conf`, so the two formats do not overwrite each other and the watcher's exact-path matching still applies to `ojuny.toml`.

Dux Modular Shell receives a different treatment. Its generated files, including `config.d/00-ojuny.json`, `clsettings.json`, `cheatsheets/binds.json` and `plugin_settings.json`, are linked individually into `~/.config/dms`. That directory stays real and writable because Dux Modular Shell creates its own files there. `lib/mk-linker.nix` writes `ojuny-config`, which creates the links, seeds `session.json`, touches the first-launch marker and clears a stale `DankMaterialShell` link. The session file itself is a writable copy in `~/.local/state/dms`, replaced only when the generated session changes.

On NixOS, a user `ojuny-config` oneshot with `restartTriggers` handles every user. On Home Manager, `xdg.configFile` places the same links and an `ojuny-config --seed` service runs as the user. The Mango wrapper calls `ojuny-config --links-only` before starting the compositor. The Dux Modular Shell wrapper is installed as `dms`, seeds the session file on `dms run`, supplies the runtime path and starts the shell. `dux-qt-runtime` is supplied by the Dux flake inputs as a separate common dependency.

### Supporting generators

- `lib/file-manager.nix` resolves the file manager package, desktop id, keybind command, MIME defaults and portal flag for `dux-files`, `nautilus` or a custom choice.
- `lib/mk-ghostty-config.nix` renders the Ojuny Ghostty settings and base16 palette into a store config.
- `lib/mk-ghostty-wrapper.nix` builds `ojuny-ghostty`, which loads the generated config before the user's config so user values win.
- `lib/defaults/*.nix` holds default Mango, Dux, clipboard, plugin and bar preset values.
- `lib/mk-plugin-defaults.nix` produces plain plugin defaults for the nested runner and `mkDefault`-wrapped defaults for the modules.
- `lib/dank-menu.nix` serialises the structured menu tree to JSON and filters null or empty values.
- `lib/stylix-colors.nix` maps Stylix base16 colours to Mango global colour tokens.
- `lib/mk-ojuny.nix` also builds `ojuny-snap` from `lib/scripts/ojuny-snap.sh` for the Super+H nine-zone snapping behavior.

### Plugin registry

The Dux Modular Shell plugin registry (`inputs.dux-plugin-registry`) is mapped into `desktop.ojuny.dux.plugins.<name>.src = mkDefault ...` for both Home Manager and NixOS, allowing overrides. `lib/defaults/plugins.nix` enables `dankMenu`, `dankKDEConnect`, `nixMonitor`, `localServices`, `scratchpadHelper` and `developerUtilities` with `mkDefault` because the default UI references them. Their runtime dependencies (`iproute2`, `kdePackages.kdeconnect-kde`) are part of the session `PATH`, with `kdeconnect` enabled as a user service on NixOS and Home Manager. The SFTP prerequisites are enabled alongside them: `services.gvfs`, `programs.ssh.startAgent` and the `SSH_AUTH_SOCK` export in `environment.d/50-ssh-agent.conf`, because Valent mounts the device under `/run/user/<uid>/gvfs` and runs `ssh-add`.

### Nested runner

`packages.default` provides the `ojuny-desktop` script that runs the wrapped session under `dbus-run-session` for a self-contained evaluation with defaults. It uses temporary `XDG_CONFIG_HOME`, `XDG_STATE_HOME`, `XDG_CACHE_HOME` and `XDG_DATA_HOME` directories, invokes the same `ojuny-config` linker as the modules, enables the shared plugin set, and places the generated Ghostty config in the temporary config home. The temporary directories disappear when the session exits and the installed Dux configuration is untouched.

### Ghostty

Terminal binds and the startup terminal use `ojuny-ghostty`. The wrapper loads the generated config first, then the user's existing `$XDG_CONFIG_HOME/ghostty/config` and `config.ghostty`, with default file loading disabled. Because later files win, existing user settings are preserved. The raw `ghostty` binary is not replaced.

## What it owns

The layer owns the option schema and its defaults, the generated TOML and JSON, the link map and the wrappers that launch the session. It also owns the session package, portals and MIME defaults, the default application list, the plugin registry defaults, file manager selection, Stylix colour mapping, wallpaper handling, the dankMenu tree and the generated Ghostty configuration. The NixOS and Home Manager modules wire MangoWM and Dux Modular Shell into the session and user services, install default apps, register portals and the session entry, and configure snap files.

## What it does not own

It does not own MangoWM or Dux Modular Shell source, their command surfaces or the runtime state the shell writes. It does not own the user's existing Ghostty configuration, which loads after the generated file and wins. It does not own hardware, the bootloader, accounts or patch selection, and it does not manage the consumer's system nixpkgs. Importing the module and setting `desktop.ojuny.enable` remain the caller's decisions. It also does not own the template's settings menu, the template's helper scripts, or components such as Dux Calendar and dsearch, which the template wires through separate modules and upstream flake inputs.

## Limits

The generated files are store paths, so editing `~/.config/dms/00-ojuny.json` or `~/.config/mango/ojuny.toml` by hand changes the running system only until the next activation. The supported change is an option plus a rebuild. That is the main tradeoff: readable and reproducible configuration in exchange for a slower edit cycle.

Because links are placed at activation, a rebuilt configuration is not live until Dux Modular Shell and MangoWM restart. The Mango watcher matches events by exact path, so changes to `ojuny.toml` reload the compositor, while a rebuild that repoints the link still needs the wrapper path to be re-read. Restarting Dux Modular Shell does not restart the compositor.

The wrappers do not replace the underlying binaries. `ojuny-ghostty` loads the generated config before the user file, but the raw `ghostty` binary still exists and bypasses it. Options that the layer does not expose require the raw `mango.global`, `mango.binds` or `dux.settings` attributes, or they are not reachable at all. Collection options override raw array forms for the same key.

`ojuny-desktop` carries its own `nixpkgs` pin and the rest of its inputs follow it. A consumer that leaves that pin unfollowed builds the shell stack against the desktop flake's nixpkgs, which can differ from the system's. The cost is a second evaluation and the chance of a module expecting a different nixpkgs revision. The Dux stack receives `dux-qt-runtime` through the Dux flake inputs; this flake does not add a runtime input or assert a quickshell version in the current design.

No performance, memory or install-time figure has been measured. The repository states that no end-to-end install is recorded, so the costs above are structural. Several options the template exposes are runtime state or derived values and have no user-facing control in the layer; the Dux settings coverage ledger records those gaps.

## Evidence

The generation and linking model is described in `DESIGN.md` in the `ojuny-desktop` repository, at commit `34462aa`. The module split, the wrapper behavior, the snap script workaround and the rename from `desktop.ojuny.dms.*` to `desktop.ojuny.dux.*` are in the same repository and in the template settings-menu documentation. The manual has not built or run the session.

## Consequence

A broken generated configuration should fail at build or activation, not after a hand edit. Diagnosis compares the store path that the link points to with the settings the running shell reports. A difference means activation or restart has not completed, not that the option was ignored. If the effective state diverges from the Nix value, check the link target, the activation oneshot or user service, and whether the running process was restarted after the link changed.

## Related pages

- [The session](session.md)
- [Configuration](configuration.md)
- [Components and troubleshooting](components-and-troubleshooting.md)

## Sources

- [ojuny-desktop README](https://github.com/ojuny-project/ojuny-desktop#readme)
- [ojuny-desktop design](https://github.com/ojuny-project/ojuny-desktop/blob/main/DESIGN.md)
- [ojuny-desktop option reference](https://github.com/ojuny-project/ojuny-desktop/blob/main/options.md)
- [Default MangoWM configuration](https://github.com/ojuny-project/ojuny-desktop/blob/main/lib/defaults/mango.nix)
- [Template settings menu](https://github.com/ojuny-project/ojuny-template/blob/main/docs/02-settings-menu.md)
- [Dux settings coverage](https://github.com/ojuny-project/ojuny-template/blob/main/docs/dux-settings-coverage.md)
- [MangoWM](https://github.com/mangowm/mango)
- [Dux Modular Shell](https://github.com/duxlabs-dev/dux-shell)
