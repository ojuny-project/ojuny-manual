# Pro desktop

> Status: draft scope only. `ojuny-pro-desktop` and `ojuny-pro-template` currently contain a README, scope notes in `DRAFT.md` and a LICENSE. No flake, module, option, preset or test is implemented.

## What this covers

The planned GNOME desktop layer for Ojuny Pro and the workplace template that consumes it. This page records what the draft repositories say they intend to provide, and where the drafts leave decisions open. It does not document working options or commands because none exist yet.

## Current repository state

`ojuny-pro-desktop` is a scope-only repository for the Pro desktop layer. Its README describes it as the desktop flake for Ojuny professional. Its `DRAFT.md` states that nothing is built and that the file describes what the repository is supposed to contain, not what it contains today.

`ojuny-pro-template` is the workplace edition of the Ojuny template. Its README describes a template tuned for the professional workplace using GNOME. Its `DRAFT.md` likewise marks the scope as a draft and says nothing is built.

Neither repository has a flake, modules, documentation pages, generated assets or tests at this stage. Installation through the Ojuny template, package evaluation and session testing are not available.

## Planned desktop layer

The draft design for `ojuny-pro-desktop` is the Pro equivalent of `ojuny-desktop`: a standalone flake that turns structured options into a configured GNOME session and exports a NixOS module and a Home Manager module. It is consumed by `ojuny-pro-template` and does not contain a host, a user, a disk layout or an installer.

The planned flake outputs are:

- `packages.ojuny-pro-desktop`: the wrapped session package.
- `nixosModules.default`: installs the session on NixOS.
- `homeManagerModules.default`: installs the session for one user.
- `apps.run`: a nested or disposable session for evaluation.
- Checks that evaluate both modules.

The planned module tree separates NixOS session wiring (`modules/nixos.nix`), Home Manager session and dconf defaults (`modules/home-manager.nix`), layout preset definitions (`modules/presets.nix`), a reviewed extension set (`modules/extensions.nix`) and branding (`modules/branding.nix`). The repository would also carry `docs/` for options, presets and design, and `tests/` for evaluation and headless checks.

### Options and layout presets

One option surface is planned to be shared by the NixOS and Home Manager modules. The namespace is still undecided; the draft names `desktop.ojuny.pro.*` and `desktop.ojuny.gnome.*` as the current candidates.

The planned surface covers:

- Layout preset: default GNOME, Windows-like or macOS-like.
- Dock and panel behaviour, overview and workspace behaviour.
- Keybinding preset selection.
- GDM and login behaviour.
- Theme, accent color, wallpaper, fonts and cursor.
- Reviewed extension enablement and per-extension settings.
- Default browser and default applications owned by the desktop layer.
- Lock screen and screen blanking policy.
- Reduced animation and accessibility defaults.

Each preset is intended to be a complete, versioned set of GNOME settings and extension configuration. A preset can be selected at install and changed later on the desktop page. The draft requires presets not to change the application set, the security baseline or the account model.

The three planned presets are:

- **Default:** stock GNOME behaviour with Ojuny branding and defaults.
- **Windows-like:** bottom panel, application menu and taskbar-style window list.
- **macOS-like:** top status bar and a bottom dock, with a global menu if the extension set supports it.

### Security defaults

The desktop layer draft lists these security defaults:

- The desktop does not add a remote access listener.
- Screen lock is enabled by default.
- Extension sources are pinned in the flake and reviewed.
- No shell integration that executes unverified code at login.
- No telemetry or online account integration.

The Pro template draft adds the workplace posture around the desktop: nixpkgs stable by default, currently targeted at the 26.11 release; every flake input from a trusted organization, with personal forks and arbitrary third-party flakes disallowed by default; disk encryption offered at install and recommended by the security page; Secure Boot supported through the existing post-install path with the same limits as the core template; firewall default-deny, SSH off by default and no remote desktop listener unless explicitly enabled; audit, update and integrity settings exposed as one Security page with a readable baseline; application sources restricted to nixpkgs and an approved Flatpak remote where a Flatpak is required; and no gaming stack, launcher integrations or Windows runtime by default.

The Pro template is meant to stay interchangeable with the regular `ojuny-template`: same top-level flake outputs, same generated file paths, same setup prompts and generator behaviour, same `@menu` and `@option` annotation rules, same patch switch behaviour and the same installer injection interface. It is individualized and has no fleet enrollment path. Fleet management belongs to `ojuny-fleet-controller` and `ojuny-fleet-manager`, which deploy their own `ojuny-endpoint` template rather than Pro.

### GDM and Home Manager limit

The Pro desktop draft inherits a limitation documented for the core desktop: the Home Manager session entry may not be scanned by GDM. The NixOS module is the primary path for a Pro workstation.

## Planned tests

The desktop draft lists these intended checks:

- Both modules evaluate.
- Each preset produces a valid set of dconf values.
- A headless GNOME session starts with the generated configuration.
- The extension allowlist contains no unpinned source.
- A rebuild changes the session without requiring a new account.

The template draft adds that the flake evaluates and the GNOME system builds, each layout preset produces a valid session, the setup script produces a bootable configuration, the installer installs the template through the generic path, and no-gaming and no-untrusted-input checks pass.

None of these tests exists yet, and no build or session has been recorded.

## Limits and non-goals

The Pro desktop and template drafts rule out or exclude:

- GNOME only. No MangoWM, Dux Modular Shell, KDE or COSMIC edition.
- No host configuration, no hardware and no users in the desktop layer.
- No professional application catalog in the desktop layer; that belongs to the template.
- No fleet server, fleet enrollment, general-purpose MDM or Entra ID replacement.
- No secrets architecture; Pro is an individualized template.
- No theme marketplace and no arbitrary extension installation.
- No custom package repository and no untrusted third-party binary cache.
- No gaming, emulation or streaming stack, and no Windows runtime by default.

Because the repositories contain only scope documents, there is no install procedure and no configuration surface to operate. Guard against treating the draft options or presets as available until implementation lands.

## Open questions

The desktop draft leaves these decisions open:

- The final option namespace.
- Whether the Windows-like and macOS-like layouts need extensions outside the GNOME core set.
- Whether the nested runner is feasible for GNOME, or whether a VM is the only evaluation path.
- Whether presets are shipped as data files or generated from Nix.
- Whether the desktop layer owns default applications or leaves them to the template.

The template draft adds:

- Whether the Windows-like preset is a GNOME extension set, a shell theme, or both.
- Whether the security page exposes a compliance report, or only configuration switches.
- Whether Flatpak is allowed at all, or whether the application set is nixpkgs-only.

## Sources

- [ojuny-pro-desktop README](https://github.com/ojuny-project/ojuny-pro-desktop#readme)
- [ojuny-pro-desktop DRAFT](https://github.com/ojuny-project/ojuny-pro-desktop/blob/main/DRAFT.md)
- [ojuny-pro-template README](https://github.com/ojuny-project/ojuny-pro-template#readme)
- [ojuny-pro-template DRAFT](https://github.com/ojuny-project/ojuny-pro-template/blob/main/DRAFT.md)
