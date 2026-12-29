# Desktop layer

> Status: implemented as a generator, untested end to end. Describes `ojuny-desktop` at commit `34462aa` and the template desktop modules. No install, build or session is recorded in the manual as tested.

## What this covers

How the desktop layer is designed, what it owns and what it does not, and the consequences of the generator model. Individual options are listed in the repository reference; generation, link layout and wrappers are under [Configuration](configuration.md), and the running surfaces are under [Surfaces](surfaces.md). This page is the architecture view.

## Claim

The desktop layer is a generator, not a fork. It renders the native configuration of MangoWM and Dux Modular Shell from one option tree under `desktop.ojuny.*`, then links the generated files into the paths both programs already read. A desktop change is therefore a Nix change: it is reviewed, built and activated like any other part of the system. The layer consumes upstream MangoWM and Dux Modular Shell, adds Ojuny defaults and integration, and does not maintain downstream forks of either program.

## What it owns

The layer owns the option schema and its defaults, the generated TOML and JSON, the link map and the wrappers that launch the session. It also owns the session package, portals and MIME defaults, the default application list, the plugin registry defaults, file manager selection, Stylix colour mapping, wallpaper handling, the dankMenu tree and the generated Ghostty configuration. The NixOS and Home Manager modules wire MangoWM and Dux Modular Shell into the session and user services, install default apps, register portals and the session entry, and configure snap files. Concrete generator modules, wrappers and file layout are under [Configuration](configuration.md); session startup is under [The session](session.md).

## What it does not own

It does not own MangoWM or Dux Modular Shell source, their command surfaces or the runtime state the shell writes. It does not own the user's existing Ghostty configuration; wrapper ordering is under [Configuration](configuration.md). It does not own hardware, the bootloader, accounts or patch selection, and it does not manage the consumer's system nixpkgs. Importing the module and setting `desktop.ojuny.enable` remain the caller's decisions. It also does not own the template's settings menu, the template's helper scripts, or components such as Dux Calendar and dsearch, which the template wires through separate modules and upstream flake inputs.

## Design consequences and limits

- Generated files are store paths, so the supported change is an option plus a rebuild. That is the main tradeoff: readable and reproducible configuration in exchange for a slower edit cycle. Generated-file, reload and restart limits are under [Configuration](configuration.md).
- The wrappers do not replace the underlying binaries. Options the layer does not expose and raw override limits are under [Configuration](configuration.md).
- The desktop flake adds no runtime input and asserts no Quickshell version in the current design. Dux runtime dependency handling is described under [Configuration](configuration.md).
- Several options the template exposes are runtime state or derived values and have no user-facing control in the layer; the Dux settings coverage ledger records those gaps.

## Evidence

The generation and linking model is described in `DESIGN.md` in the `ojuny-desktop` repository, at commit `34462aa`. The module split, the wrapper behavior, the snap script workaround and the rename from `desktop.ojuny.dms.*` to `desktop.ojuny.dux.*` are in the same repository and in the template settings-menu documentation. The manual has not built or run the session.

## Consequence

A broken generated configuration should fail at build or activation, not after a hand edit. Diagnosis compares the store path that the link points to with the settings the running shell reports. A difference means activation or restart has not completed, not that the option was ignored; check the link and activation steps under [Configuration](configuration.md).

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
