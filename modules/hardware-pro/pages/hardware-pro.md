# Pro hardware

> Status: draft scope. Nothing is built; the repository contains only a README and DRAFT.

## What this covers

The planned hardware position of `ojuny-pro-template`, the workplace edition of
the Ojuny template. The DRAFT describes a GNOME-only template for professional
users, individualized rather than fleet-managed, with the same top-level flake
outputs and the same generated hardware, host and user paths as the core
template.

## Planned scope

- The DRAFT lists hardware report, boot and recovery among the planned settings
  pages, with the same `@menu` and `@option` rules and the same installer
  injection interface as the core template.
- The compatibility section says the setup prompts and generator behavior stay
  the same as the core template, so hardware and host generation would follow
  the shared template contract.
- The security posture mentions disk encryption offered at install and Secure
  Boot through the existing post-install path with the same limits as the core
  template.
- There is no `flake.nix`, `modules/` directory, hardware table, facter backend,
  generator script or test in the repository at this commit, so no profile
  selection, GPU variant resolution, kernel choice or device quirk behavior is
  implemented.

## Limits

The repository is a scope draft only. It cannot be installed, built or
evaluated, and it defines no concrete hardware support list, hardware report
implementation, architecture support or validation. The DRAFT itself says
nothing is built and leaves the security page details open.

## Sources

- [Pro template README](https://github.com/ojuny-project/ojuny-pro-template)
- [Pro template DRAFT](https://github.com/ojuny-project/ojuny-pro-template/blob/main/DRAFT.md)
