# Pro template

> Status: draft scope. Nothing is built. `ojuny-pro-template`, `ojuny-pro-installer` and `ojuny-pro-desktop` each contain a README and a DRAFT scope file, not a flake, module tree, installer, ISO or desktop implementation.

## What this covers

What the Ojuny Pro draft is meant to become: the GNOME workplace edition, its template-specific security posture and compatibility requirement, the planned installer, documentation and test plans, and the limits and open questions in the draft files. It describes scope only. There is no install command, setup app, buildable system or runnable desktop yet. The GNOME desktop layer, option surface and layout presets belong to Pro desktop in pro-desktop.

## Purpose

The workplace edition of the Ojuny template targets professional and workplace users rather than home, gaming and development users. It replaces MangoWM and Dux Modular Shell with GNOME and treats security and a small trusted input set as first-class requirements.

The draft requires Pro to remain interchangeable with the regular `ojuny-template`: the installer, settings GUI and patch system must be able to consume it without a product-specific fork of their own logic. Pro is individualized like the core template, not fleet-managed, and has no enrollment path. Central management belongs to `ojuny-fleet-controller`, which deploys its own integrated `ojuny-endpoint` template to managed devices.

## Desktop layer

GNOME is the only desktop. The early COSMIC edition is out of scope; MangoWM, Dux Modular Shell, KDE and other desktops are not planned. GDM is the display manager, with the same account and login contract as the core template.

The planned desktop flake, option surface, layout presets and desktop-layer security defaults are described in Pro desktop in pro-desktop.

## Security posture

Template-specific security requirements:

- Nixpkgs stable by default, currently targeted at the 26.11 release.
- Every flake input must come from a trusted organization. Ojuny-owned repositories count as trusted; personal forks and arbitrary third-party flakes are not allowed by default.
- Disk encryption is offered at install and recommended by the security page, not silently forced.
- Secure Boot is supported through the existing post-install path with the same hardware and recovery limits as the core template; see Secure Boot in secure-boot. Automatic enrollment is not part of the installer plan.
- Firewall is default-deny, SSH is off by default, and no remote desktop listener runs unless explicitly enabled.
- Audit, update and integrity settings are exposed as one Security page with a readable baseline.
- Application sources are restricted to nixpkgs and an approved Flatpak remote where a Flatpak is required. Whether Flatpak is allowed at all is still open.
- There is no gaming stack, no launcher integration and no Windows runtime by default.

Desktop-layer security defaults belong to Pro desktop in pro-desktop.

## Compatibility with the core template

Pro intends to follow the shared template contract and setup flow without product-specific forks. Flake module contract in core owns the flake outputs, generated module paths, annotation rules, patch behavior and installer injection interface; Setup script install in install owns the setup prompts and generator behavior. Fleet is not a consumer; it deploys `ojuny-endpoint` instead.

These are requirements, not verified behavior. The repositories currently contain no flake or generated files to check.

## Planned installer

`ojuny-pro-installer` is planned as the install media for Pro. It would install the Pro template by default while keeping generic installer behavior so an organization can point it at another Ojuny template. It reuses the terminal installer's engine and does not own a separate partitioning or user-generation path. The planned ISO variants and generic installer behavior are summarized under Draft product installers in Install routes overview in install.

Pro-specific planned flow: choose the GNOME layout preset, choose disk with optional LUKS2 encryption and bootloader mode, create the administrator account and hostname, review the security baseline and any disabled control, install, then reboot into GDM. The summary would list firewall, SSH, remote desktop and update policy. There is no telemetry, cloud account or remote management connection, and Pro is not enrolled in Fleet.

Installer scope limits in the draft: `x86_64-linux` only, no Wi-Fi in unattended installs, no NTFS resizing or BitLocker handling, no automatic Secure Boot enrollment, no Fleet server or enrollment, no custom Pro package repository and no certification or enterprise support claim.

## Documentation and test plans

Planned template documentation: what each GNOME layout preset changes, the security baseline and each control's default, the trusted input policy and how to propose a new input, a compatibility statement against the core template, and the differences an administrator should know.

Planned installer documentation: install screens and preset choices, what each security control does and its default, offline and discovery variants and disk requirements, supported firmware and boot order behaviour.

Desktop-layer documentation and test plans belong to Pro desktop in pro-desktop.

Planned template and installer tests, none implemented yet:

- Template: the flake evaluates and the GNOME system builds; each layout preset produces a valid session; setup produces a bootable configuration; the installer installs through the generic path; a no-gaming check and a no-untrusted-input check pass.
- Installer: each ISO boots in QEMU; a Pro install reaches GDM with each layout preset; an offline install completes without network; an attended install of a non-Pro Ojuny template succeeds; an encrypted install prompts and boots correctly.

## Limits and open questions

Limits from the drafts:

- Nothing is built. There is no flake, setup app, ISO, installer, GNOME session, extension allowlist or package to run; all statements here are planned scope.
- GNOME only. No MangoWM, Dux Modular Shell, KDE or COSMIC edition.
- Individualized template only. No fleet server, fleet enrollment, general MDM or Entra ID replacement claim. No secrets architecture.
- No gaming, emulation or streaming stack. No Windows runtime by default.
- No custom package repository and no untrusted third-party binary cache.
- The installer draft is `x86_64-linux` only and has no certification or enterprise support promise.

Open questions recorded in the Pro template and installer drafts:

- Does the Security page expose a compliance report or only configuration switches?
- Is Flatpak allowed at all, or is the application set nixpkgs-only?
- Is the Pro installer graphical or terminal? The workplace target suggests a guided graphical flow, but the installer engine is terminal-first.
- Are layout presets fixed at install, or changeable only after first boot? The template draft says selectable at install and changeable from the settings page.
- Does the offline image include only the professional application closure, or also a local cache server?

Desktop-layer open questions belong to Pro desktop in pro-desktop.

## Sources

- [ojuny-pro-template README](https://github.com/ojuny-project/ojuny-pro-template#readme)
- [ojuny-pro-template DRAFT](https://github.com/ojuny-project/ojuny-pro-template/blob/main/DRAFT.md)
- [ojuny-pro-installer README](https://github.com/ojuny-project/ojuny-pro-installer#readme)
- [ojuny-pro-installer DRAFT](https://github.com/ojuny-project/ojuny-pro-installer/blob/main/DRAFT.md)
- [ojuny-pro-desktop README](https://github.com/ojuny-project/ojuny-pro-desktop#readme)
- [ojuny-pro-desktop DRAFT](https://github.com/ojuny-project/ojuny-pro-desktop/blob/main/DRAFT.md)
