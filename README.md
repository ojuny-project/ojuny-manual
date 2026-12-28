# ojuny-manual

The modular Ojuny manual. It is the long-form guide to installing Ojuny, the
desktop, settings, updates, the command line, patches, templates, products,
hardware and every included tool.

One Markdown module tree feeds three outputs: GitHub renders the pages, the
flake builds an mdBook manual per module set, and each set ships as an offline
Nix package with the Markdown tree, a launcher, a desktop entry, an icon, and
an `fzf` + `bat` TTY reader.

**Build and package status: verified on x86_64-linux, 2026-12-28.** `nix build`,
`nix flake check`, `--list`, and `--path` pass. The TTY reader is covered by the
package check with stub `fzf` and `bat` binaries; it has not been exercised in a
live terminal session.

## Modules and sets

Every page lives under `modules/<id>/pages/` and has a manifest at
`modules/<id>/module.nix`. A set starts from the `core` module and adds any
other module ids. The flake composes the selected pages, writes `SUMMARY.md`
and `book.toml`, and builds the book and offline package from that set.

Pre-configured sets live in `nix/sets.nix`:

- `minimal`
- `mainline`
- `pro`
- `console`
- `homeserver`
- `modular-server`
- `obunny`
- `ci-server`
- `fleet`
- `cluster`
- `pentest-server`
- `full`

Each variant set contains the shared modules it uses plus its template,
desktop, hardware and tool modules.

### Build and run a set

Every pre-configured set is a top-level package named after the set, so it can
be built or run directly:

```
nix run .#mainline
nix run .#full
nix build .#mainline
nix build .#mainline-book
nix build .#full-book
```

`packages.default` and `packages.book` are the `full` set, kept for templates
that consume the complete manual. `packages.<set>` is the runnable manual
package for every pre-configured set and `packages.<set>-book` is its mdBook
package.

### Compose a custom set

`lib.mkBook` and `lib.mkManual` take a module list, about which `core` is
always included:

```nix
{
  inputs.ojuny-manual.url = "github:ojuny-project/ojuny-manual";
  inputs.nixpkgs.follows = "nixpkgs";

  outputs = { nixpkgs, ojuny-manual, ... }: {
    packages.x86_64-linux.manual-custom =
      ojuny-manual.lib.mkManual {
        pkgs = nixpkgs.legacyPackages.x86_64-linux;
        modules = [ "install" "users" "cli" "settings-menu" "nix-cleaner" ];
        title = "Ojuny Manual: Custom";
      };
  };
}
```

`ojuny-manual.lib.modules` lists every module manifest and
`ojuny-manual.lib.sets` lists the pre-configured sets.

## Install through the template

The manual is consumed by the Ojuny templates as a flake input and installed
by the template as part of the system. Use the template's settings page or
flake configuration to add or enable it; do not install it into a user
profile. The template packages expose the manual as
`inputs.ojuny-manual.packages.<system>.default` or a set-specific package.

To try a set without installing it, use `nix run` or `nix shell`:

```
nix run .#full
nix shell nixpkgs#fzf nixpkgs#bat nixpkgs#python3 nixpkgs#xdg-utils
```

## Read offline

```
ojuny-manual
```

With no argument the launcher opens the chapter picker when stdout is a terminal
and no display is set. Otherwise it opens a browser.

```
ojuny-manual --gui     # browser
ojuny-manual --tty     # chapter picker even with a display
ojuny-manual --path    # print the installed Markdown directory
ojuny-manual --list    # chapter titles, one per line
ojuny-manual --serve   # serve on 127.0.0.1 and print the URL
```

The TTY reader uses `fzf` to pick a chapter and `bat` for the preview. Enter
opens the chapter through a `fzf` pager: type to filter, arrows or the mouse
scroll, `/` searches, and `Esc` or `Enter` exits.

## Rebuild

After editing the manual flake, validate it with `nix flake check` and rebuild
the system with:

```
sudo ojuny rebuild
```

The command wraps the flake rebuild for the configured host. Rebuild mode
variants such as `boot`, `switch`, `test` and `rollback` are documented in the
CLI module.

## Build

```
nix build
./result/bin/ojuny-manual --list
```

To build a single set with mdbook on `PATH`, the flake writes the composed
`SUMMARY.md` and `book.toml`; use `nix build .#<set>-book` for a reproducible
result.

## Checks

```
nix flake check
```

The checks validate every module manifest and page file, relative Markdown
links, banned installation and rebuild commands, every pre-configured set's
book and manual, the launcher, and the compiler-builder inventory.

## Releases

A `v*` tag, a manual workflow run, or a commit on `main` whose title starts with
a version such as `v0.1.0` builds `ojuny-manual-x86_64` and
`ojuny-manual-flake.tar.gz`.

The release flake installs the prebuilt full manual without compiling:

```nix
inputs.ojuny-manual.url =
  "tarball+https://github.com/ojuny-project/ojuny-manual/releases/download/vX.Y.Z/ojuny-manual-flake.tar.gz";
```

Add the package to the template's package list rather than a user profile.

## License

GPL-3.0. See [LICENSE](LICENSE).
