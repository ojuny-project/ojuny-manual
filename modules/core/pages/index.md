# Ojuny Manual

> Status: modular manual under construction. Core pages describe the 2026-12-29 template source and CLI contract; features marked untested have no recorded end-to-end run.

## What this covers

This is the long-form guide to Ojuny: installing it, using the desktop, changing settings, updating, patching, and working from the command line. It expands the summaries on the project site and links to each repository for reference. It assumes you can open a terminal and read output, but may not know Nix.

## Modular manual sets

The manual source is a tree of modules. Each module directory contains a `module.nix` manifest and its Markdown pages. The manifest declares the module id, title, description, sort order, part, required modules, and page list.

The catalog in `nix/sets.nix` composes named sets from those modules: minimal, mainline, pro, console, homeserver, modular-server, obunny, ci-server, fleet, cluster, pentest-server, and full. The `full` set includes every module. Every other set includes core automatically and follows the `requires` entries of the modules it selects. The same Markdown tree feeds the GitHub view, the mdBook site, and the offline package.

One module owns one part of the system. Core pages cover the shared system configuration, Nix settings, flake module contract, and this overview. Other modules cover installation, users, desktop components, applications, server products, and the command line where their pages exist.

## Status words

Each page starts with a status line. The words describe what is known about that page and the revision it names:

- `implemented` means the code or documentation exists in the named repository. The status line states what was verified; implemented does not by itself mean a live end-to-end run happened.
- `untested` means the code exists and the page describes it, but nobody recorded a run end to end. Treat commands on an untested page as the intended procedure, and report what happens if one fails.
- `pending` means scheduled work is not complete, so parts of the described command surface may not be implemented yet.
- `draft scope` means a planned installer or component with no built image or implementation at the revision described.
- `in progress` or `under construction` marks a feature whose mechanism is documented while implementation is still moving.

A status applies only to the page and revision it names. Later commits can change behavior before the status is updated.

## Reading offline

The Reading offline page documents the offline package, its terminal reader, and what to do when neither reader opens. The same Markdown builds into a static site and an offline Nix package with a launcher, a desktop entry, an icon, and an `fzf` + `bat` TTY reader. The offline package needs no Ojuny desktop, no `ojuny` command, no portal, no D-Bus, and no network.

The launcher accepts `--gui` for the browser, `--tty` for the chapter picker, `--path` for the installed Markdown directory, `--list` for chapter titles, and `--serve` for a temporary local server. The Reading offline page covers how to start each mode and how to navigate the chapter picker.

## Temporary tools and rebuilds

Installation goes through the Ojuny template. For temporary package execution, use `nix shell`, `nix run`, `ojuny shell`, or `ojuny build`; `ojuny shell` and `ojuny build` run Nix with `nix-output-monitor` output when the CLI is available. Apply configuration changes on an installed system with `sudo ojuny rebuild`, or choose a mode such as `boot`, `test`, or `rollback`.

## Limits

This overview does not document options or commands owned by other repositories. Module coverage changes with the repository tree, and pages can be marked untested or incomplete. No install route has a recorded end-to-end run on hardware across all products. Repository docs and checks remain the source of truth for details beyond a page's status line.

## Sources

- [ojuny-manual repository](https://github.com/ojuny-project/ojuny-manual)
- [ojuny-template repository](https://github.com/ojuny-project/ojuny-template)
- [ojuny-cli repository](https://github.com/ojuny-project/ojuny-cli)
