# Pro template

> Status: draft scope. Nothing is built. `ojuny-pro-template`, `ojuny-pro-installer` and `ojuny-pro-desktop` each contain a README and a DRAFT scope file, not a flake, module tree, installer, ISO or desktop implementation.

## What this covers

What the Ojuny Pro draft is meant to become: the GNOME workplace edition, layout presets, security posture, compatibility requirement with the core template, the planned installer and desktop layer, documentation and test plans, and the limits and open questions in the draft files. It describes scope only. There is no install command, setup app, buildable system or runnable desktop yet.

## Purpose

The workplace edition of the Ojuny template targets professional and workplace users rather than home, gaming and development users. It replaces MangoWM and Dux Modular Shell with GNOME and treats security and a small trusted input set as first-class requirements.

The draft requires Pro to remain interchangeable with the regular `ojuny-template`: the installer, settings GUI and patch system must be able to consume it without a product-specific fork of their own logic. Pro is individualized like the core template, not fleet-managed, and has no enrollment path. Central management belongs to `ojuny-fleet-controller`, which deploys its own integrated `ojuny-endpoint` template to managed devices.

## GNOME desktop plan

- GNOME is the only desktop. The early COSMIC edition is out of scope; MangoWM, Dux Modular Shell, KDE and other desktops are not planned.
- GDM is the display manager, with the same account and login contract as the core template.
- GNOME extensions are limited to a reviewed allowlist with pinned sources.
- The desktop layer is a separate `ojuny-pro-desktop` flake, comparable to `ojuny-desktop`. It would turn structured options into a configured GNOME session and export a wrapped session package, a NixOS module, a Home Manager module and a nested or disposable `apps.run` session, with checks for both modules. It contains no host, user, disk layout or installer.
- The planned option surface covers layout preset, dock and panel behaviour, overview and workspace behaviour, keybinding preset, GDM and login behaviour, theme, accent colour, wallpaper, fonts, cursor, reviewed extension enablement, default browser and applications, lock screen and screen blanking, and reduced animation and accessibility defaults. The final namespace is undecided between `desktop.ojuny.pro.*` and `desktop.ojuny.gnome.*`.
- The desktop draft forbids a remote access listener, enables the screen lock by default, pins extension sources, forbids login-time execution of unverified code, and excludes telemetry and online accounts. The Home Manager session entry may not be scanned by GDM, as documented for the core desktop, so the NixOS module is the primary path.

## Layout presets

Each preset is planned as a complete, versioned set of GNOME settings and extension configuration. A preset can be selected at install and changed later on the desktop page. Presets control panel placement, dock, overview behaviour and keybindings, not the application set, security baseline or account model.

- Default: stock GNOME behaviour with Ojuny branding and defaults.
- Windows-like: bottom panel, application menu and taskbar-style window list.
- macOS-like: top status bar, bottom dock, and a global menu if the extension set supports it.

## Security posture

- Nixpkgs stable by default, currently targeted at the 26.11 release.
- Every flake input must come from a trusted organization. Ojuny-owned repositories count as trusted; personal forks and arbitrary third-party flakes are not allowed by default.
- Disk encryption is offered at install and recommended by the security page, not silently forced.
- Secure Boot is supported through the existing post-install path with the same hardware and recovery limits as the core template. Automatic enrollment is not part of the installer plan.
- Firewall is default-deny, SSH is off by default, and no remote desktop listener runs unless explicitly enabled.
- Audit, update and integrity settings are exposed as one Security page with a readable baseline.
- Application sources are restricted to nixpkgs and an approved Flatpak remote where a Flatpak is required. Whether Flatpak is allowed at all is still open.
- There is no gaming stack, no launcher integration and no Windows runtime by default.

## Compatibility with the core template

The draft requires the same integration contract as `ojuny-template`, with no product-specific fork of the installer, settings GUI or patch logic:

- Same top-level flake outputs: `nixosConfigurations.<host>`, `nixosModules.default` and setup apps.
- Same generated hardware, host and user module paths, plus the same setup prompts and generator behaviour.
- Same `@menu` and `@option` annotation rules and patch switch behaviour.
- Same installer injection interface, so the installer, CLI and lifecycle scripts can consume a Pro host without special cases. Fleet is not a consumer; it deploys `ojuny-endpoint` instead.

These are requirements, not verified behavior. The repositories currently contain no flake or generated files to check.

## Planned installer

`ojuny-pro-installer` is planned as the install media for Pro. It would install the Pro template by default while keeping generic installer behavior so an organization can point it at another Ojuny template. It reuses the terminal installer's engine and does not own a separate partitioning or user-generation path.

Planned media: attended online ISO, attended offline ISO with the full Pro closure, attended discovery ISO using local Ojuny cache peers, and an unattended ISO with a declarative answer file.

Planned flow: choose the template (Pro by default), choose the GNOME layout preset, choose disk with optional LUKS2 encryption and bootloader mode, create the administrator account and hostname, review the security baseline and any disabled control, install, then reboot into GDM. The summary would list firewall, SSH, remote desktop and update policy. There is no telemetry, cloud account or remote management connection, and Pro is not enrolled in Fleet.

Installer scope limits in the draft: `x86_64-linux` only, no Wi-Fi in unattended installs, no NTFS resizing or BitLocker handling, no automatic Secure Boot enrollment, no Fleet server or enrollment, no custom Pro package repository and no certification or enterprise support claim.

## Documentation and test plans

Planned template documentation: what each GNOME layout preset changes, the security baseline and each control's default, the trusted input policy and how to propose a new input, a compatibility statement against the core template, and the differences an administrator should know.

Planned installer documentation: install screens and preset choices, what each security control does and its default, offline and discovery variants and disk requirements, supported firmware and boot order behaviour.

Planned desktop documentation: every option and default, exact preset contents, the extension allowlist and rationale, session generation and linking, and the Home Manager display-manager limitation.

Planned tests, none implemented yet:

- Template: the flake evaluates and the GNOME system builds; each layout preset produces a valid session; setup produces a bootable configuration; the installer installs through the generic path; a no-gaming check and a no-untrusted-input check pass.
- Installer: each ISO boots in QEMU; a Pro install reaches GDM with each layout preset; an offline install completes without network; an attended install of a non-Pro Ojuny template succeeds; an encrypted install prompts and boots correctly.
- Desktop: both modules evaluate; each preset produces valid dconf values; a headless GNOME session starts with the generated configuration; the extension allowlist has no unpinned source; a rebuild changes the session without requiring a new account.

## Limits and open questions

Limits from the drafts:

- Nothing is built. There is no flake, setup app, ISO, installer, GNOME session, extension allowlist or package to run; all statements here are planned scope.
- GNOME only. No MangoWM, Dux Modular Shell, KDE or COSMIC edition.
- Individualized template only. No fleet server, fleet enrollment, general MDM or Entra ID replacement claim. No secrets architecture.
- No gaming, emulation or streaming stack. No Windows runtime by default.
- No custom package repository and no untrusted third-party binary cache.
- The installer draft is `x86_64-linux` only and has no certification or enterprise support promise.

Open questions recorded in the drafts:

- Is the Windows-like preset a GNOME extension set, a shell theme, or both?
- Does the Security page expose a compliance report or only configuration switches?
- Is Flatpak allowed at all, or is the application set nixpkgs-only?
- Is the Pro installer graphical or terminal? The workplace target suggests a guided graphical flow, but the installer engine is terminal-first.
- Are layout presets fixed at install, or changeable only after first boot? The template draft says selectable at install and changeable from the settings page.
- Does the offline image include only the professional application closure, or also a local cache server?
- What is the final desktop option namespace: `desktop.ojuny.pro.*` or `desktop.ojuny.gnome.*`?
- Do the Windows-like and macOS-like layouts need extensions outside the GNOME core set?
- Is a nested runner feasible for GNOME, or is a VM the only evaluation path?
- Are presets shipped as data files or generated from Nix?
- Does the desktop layer own default applications, or does the template?

## Sources

- [ojuny-pro-template README](https://github.com/ojuny-project/ojuny-pro-template#readme)
- [ojuny-pro-template DRAFT](https://github.com/ojuny-project/ojuny-pro-template/blob/main/DRAFT.md)
- [ojuny-pro-installer README](https://github.com/ojuny-project/ojuny-pro-installer#readme)
- [ojuny-pro-installer DRAFT](https://github.com/ojuny-project/ojuny-pro-installer/blob/main/DRAFT.md)
- [ojuny-pro-desktop README](https://github.com/ojuny-project/ojuny-pro-desktop#readme)
- [ojuny-pro-desktop DRAFT](https://github.com/ojuny-project/ojuny-pro-desktop/blob/main/DRAFT.md)
