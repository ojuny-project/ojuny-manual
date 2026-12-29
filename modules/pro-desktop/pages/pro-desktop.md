# Pro desktop

> Status: draft scope only. `ojuny-pro-desktop` currently contains a README, scope notes in `DRAFT.md` and a LICENSE. No flake, module, option, preset or test is implemented.

## What this covers

The planned GNOME desktop layer for Ojuny Pro: repository state, planned outputs and module tree, option surface, layout presets, security defaults, tests and open questions. The workplace template, its security posture, compatibility contract and installer are covered by the Pro template page in the pro module.

## Current repository state

`ojuny-pro-desktop` is a scope-only repository for the Pro desktop layer. Its README describes it as the desktop flake for Ojuny professional, and its `DRAFT.md` states that nothing is built and describes what the repository is supposed to contain, not what it contains today. `ojuny-pro-desktop` has no flake, modules, documentation pages, generated assets or tests. Package evaluation and session testing are not available.

## Planned desktop layer

The draft design is the Pro equivalent of `ojuny-desktop`: a standalone flake that turns structured options into a configured GNOME session and exports a NixOS module and a Home Manager module. It is consumed by `ojuny-pro-template` and does not contain a host, a user, a disk layout or an installer. Planned flake outputs are `packages.ojuny-pro-desktop`, the wrapped session package; `nixosModules.default`; `homeManagerModules.default`; `apps.run` for a nested or disposable session; and checks that evaluate both modules.

The planned module tree separates NixOS session wiring (`modules/nixos.nix`), Home Manager session and dconf defaults (`modules/home-manager.nix`), layout preset definitions (`modules/presets.nix`), a reviewed extension set (`modules/extensions.nix`) and branding (`modules/branding.nix`), with `docs/` for options, presets and design and `tests/` for evaluation and headless checks.

### Options and layout presets

One option surface is planned to be shared by the NixOS and Home Manager modules. The namespace is still undecided between `desktop.ojuny.pro.*` and `desktop.ojuny.gnome.*`. The planned surface covers layout preset, dock and panel behaviour, overview and workspace behaviour, keybinding preset selection, GDM and login behaviour, theme, accent colour, wallpaper, fonts and cursor, reviewed extension enablement and settings, default browser and applications owned by the desktop layer, lock screen and screen blanking policy, and reduced animation and accessibility defaults.

Each preset is intended to be a complete, versioned set of GNOME settings and extension configuration, selectable at install and changeable later on the desktop page. Presets must not change the application set, security baseline or account model. The three planned presets are **Default** (stock GNOME with Ojuny branding and defaults), **Windows-like** (bottom panel, application menu and taskbar-style window list) and **macOS-like** (top status bar and bottom dock, with a global menu if the extension set supports it).

### Security defaults and session entry

The desktop layer draft lists these security defaults: no remote access listener, screen lock enabled by default, extension sources pinned in the flake and reviewed, no shell integration that executes unverified code at login, and no telemetry or online account integration.

The NixOS module is the primary path for a Pro workstation. The Home Manager session-entry display-manager limitation is described under `Configuration` in `ojuny-desktop`.

## Planned tests

The desktop draft lists these intended checks: both modules evaluate; each preset produces a valid set of dconf values; a headless GNOME session starts with the generated configuration; the extension allowlist contains no unpinned source; and a rebuild changes the session without requiring a new account. None of these tests exists yet, and no build or session has been recorded.

## Limits and non-goals

The Pro desktop draft excludes host configuration, hardware and users from the desktop layer, a professional application catalog (that belongs to the template), and a theme marketplace or arbitrary extension installation. Product-wide limits and non-goals are on the Pro template page in the pro module.

Because `ojuny-pro-desktop` contains only scope documents, there is no configuration surface to operate. Guard against treating the draft options or presets as available until implementation lands.

## Open questions

The desktop draft leaves these decisions open: the final option namespace; whether the Windows-like and macOS-like layouts need extensions outside the GNOME core set; whether the nested runner is feasible for GNOME or whether a VM is the only evaluation path; whether presets are shipped as data files or generated from Nix; and whether the desktop layer owns default applications or leaves them to the template.

## Sources

- [ojuny-pro-desktop README](https://github.com/ojuny-project/ojuny-pro-desktop#readme)
- [ojuny-pro-desktop DRAFT](https://github.com/ojuny-project/ojuny-pro-desktop/blob/main/DRAFT.md)
