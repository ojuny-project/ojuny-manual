# REpkg

> Status: stub. The repository contains only a two-line README, a license file, and a `.gitignore`; there is no flake, NixOS module, source code, command, options reference, or test suite in this checkout.

## What this covers

What the repository currently records about REpkg and what is missing. There is no implementation to document yet, so this page is limited to the stated purpose and the gaps.

## Purpose

The README describes REpkg as an "automated re-packaging CLI for foreign-distro binaries to nixOS". It does not name supported distributions, package formats, dependencies, or output layouts.

## Current state

The repository contains `README.md` with the title `# REpkg` and the one-line description above, `LICENSE`, and `.gitignore` for build and direnv outputs.

It has no `flake.nix`, package output, app, or release metadata; no NixOS or Home Manager module or template settings switch; no source code, CLI parser, executable, or documentation for input formats, generated derivations, dependency discovery, or verification; and no tests, CI workflows, or issue-facing usage guide.

## Enablement and usage

There is no Ojuny template switch, flake input, module option, or temporary `nix run` or `nix shell` command because the repository exposes no flake or package. It cannot be installed or run from this checkout.

## Limits

- No usage, options, defaults, or output format can be documented from the repository beyond the one-line intent.
- No security model is recorded: there is no statement about how foreign binaries are verified, patched, sandboxed during packaging, or checked for dependencies and dynamic library paths.
- The README gives no status, release plan, or supported architecture list.

## Sources

- [REpkg README](https://github.com/ojuny-project/REpkg/blob/main/README.md)
- [REpkg repository](https://github.com/ojuny-project/REpkg)
