# Reading offline

> Status: the package and launcher checks pass as of 2026-11-28, but the TTY reader is covered only with stub `fzf` and `bat` binaries and has not been exercised in a live terminal session.

## What this covers

The Ojuny manual ships as a Nix package with the built HTML book, the Markdown tree, a launcher, a desktop entry, an icon, and an `fzf` and `bat` TTY reader. The package needs no Ojuny desktop, no `ojuny` command, no D-Bus session, no portal and no network.

This page covers the launcher options, reading in a terminal, opening from the desktop, serving the book locally, temporary use, building from source, installation through the Ojuny template, modular manual sets and custom modules, and current limits.

## Launcher commands

The `ojuny-manual` launcher has six behaviors:

```sh
ojuny-manual          # pick the reader from the session
ojuny-manual --gui    # open the HTML book in a browser
ojuny-manual --tty    # force the terminal chapter picker
ojuny-manual --path   # print the installed Markdown directory
ojuny-manual --list   # print chapter titles, one per line
ojuny-manual --serve  # serve the HTML book on 127.0.0.1
```

With no option the launcher checks the session. If standard output is a terminal and neither `DISPLAY` nor `WAYLAND_DISPLAY` is set, it opens the TTY chapter picker. Otherwise it behaves like `--gui`.

`--path` and `--list` only inspect the installed tree. `--path` prints the directory holding `SUMMARY.md` and the chapter files. `--list` reads `SUMMARY.md` and prints each chapter title on its own line without opening a reader. Neither opens a browser or terminal UI.

`-h` and `--help` print usage. An unknown option prints usage to standard error and exits 2. A missing book index or chapter list exits 1 with a message naming the missing path.

The packaged launcher is wrapped to set `OJUNY_MANUAL_HOME` to its own `share/ojuny-manual` directory and to prepend `bat`, `fzf`, `python3` and `xdg-utils` to `PATH`. Running the script from a source checkout locates the book or repository root relative to the script.

## In a terminal

```sh
ojuny-manual --tty
```

The TTY reader needs both `fzf` and `bat`. If either is missing, the launcher prints `ojuny-manual: the TTY reader needs both fzf and bat.`, prints the chapter list to standard error, and exits 1.

The picker reads the chapter table from `SUMMARY.md` and shows chapter titles in reverse layout with a `bat` Markdown preview on the right. Type to filter, use the arrow keys to move, and press Enter to open a chapter. Esc quits without opening one. The preview runs:

```sh
bat --style=plain --color=always --paging=never <md-dir>/<chapter>
```

The selected chapter opens through an `fzf` pager fed by `bat --style=plain --color=always`. Scroll with the arrow keys, the mouse, or Page Up and Page Down. `/` searches the page. Esc or Enter exits. The pager uses the user's `fzf` and `bat` colors and keys; the manual sets neither.

The reader shows Markdown text only. Theme and keybind sections in the book describe the Ojuny desktop session, not the reader.

## From the desktop

```sh
ojuny-manual --gui
```

The desktop menu entry runs the same command. The launcher tries `xdg-open` on the local `file://` URL of the HTML index, then tries `$BROWSER`, and if neither opens it prints the index path to standard output. No browser is bundled.

The interactive browser book is built by `mdbook`. Links to repositories and the project site need network access.

## Serving the book

```sh
ojuny-manual --serve
```

`--serve` requires `python3`. It asks the kernel for a free port on `127.0.0.1`, prints `http://127.0.0.1:<port>/`, changes into the installed HTML book directory and runs `python3 -m http.server --bind 127.0.0.1 <port>` in the foreground. Ctrl-C stops it, and nothing remains running after the shell exits. It binds only to loopback.

## Temporary use and installation

The manual is consumed by the Ojuny template as the `ojuny-manual` flake input and package. Installation goes through the Ojuny template; the package is installed as part of the system configuration, not through a user package profile. The template adds it to `environment.systemPackages` and lets you choose `ojuny.manual.source` as `source`, `latest` or `tag`, with `ojuny.manual.tag` naming the release when `tag` is selected. On a running Ojuny system, apply the configuration with:

```sh
sudo ojuny rebuild
```

To run the manual without adding it to the system, use `nix run`, `nix shell`, `ojuny shell` or `ojuny build`:

```sh
nix run github:ojuny-project/ojuny-manual
nix run github:ojuny-project/ojuny-manual -- --list
nix run github:ojuny-project/ojuny-manual -- --tty
nix shell github:ojuny-project/ojuny-manual
```

For a custom template, add the manual repository as a flake input and include its `packages.<system>.default` in the system packages. The release flake tarball installs the prebuilt book and launcher without compiling:

```nix
inputs.ojuny-manual.url =
  "tarball+https://github.com/ojuny-project/ojuny-manual/releases/download/vX.Y.Z/ojuny-manual-flake.tar.gz";
```

The release flake exposes packages only, not the modular source tree.

## Build from source

```sh
git clone https://github.com/ojuny-project/ojuny-manual
cd ojuny-manual
nix build
./result/bin/ojuny-manual --list
```

For the HTML book alone, with `mdbook` on `PATH`:

```sh
mdbook build
```

The output lands in `book/`, which is ignored by Git. The flake also exposes `packages.<system>.book` for the full HTML book, and `packages.<system>.default` for the complete offline package. The default app points at the packaged launcher.

## Modular manual sets

The manual source is assembled from modules under `modules/`. Each module is a directory named with its module id and contains a `module.nix` manifest and a `pages/` directory. The flake exposes:

- `packages.<system>.default`: the complete offline package for the full set.
- `packages.<system>.book`: the full HTML book.
- `packages.<system>.manuals.<set>` and `packages.<system>.books.<set>`: one package or book per configured set.
- `apps.<system>.default`: the packaged `ojuny-manual` launcher.
- `lib.modules`, `lib.sets`, `lib.mkBook` and `lib.mkManual`: the module catalog, sets and builders.

Preconfigured sets are defined in `nix/sets.nix`: `minimal`, `mainline`, `pro`, `console`, `homeserver`, `modular-server`, `obunny`, `ci-server`, `fleet`, `cluster` and `pentest-server`, plus the generated `full` set. Each set has a title and a list of module ids.

When a set is resolved, `core` is included automatically if it is not already listed. Unknown module ids and unknown dependencies stop evaluation. Dependencies listed in `requires` are collected recursively. Modules are sorted by `order`, then by id. The generated `SUMMARY.md` starts with the cover page from `core` and groups module pages by their `part`, in module order.

## Custom modules

A module manifest declares `id`, `title`, `description`, `order`, `part`, `requires` and `pages`. The `id` must match the directory name. Each page entry has a `title` and a `file` under the module's `pages/` directory, and page files must not repeat within a module. A module with no pages, a missing page file, an id mismatch, a duplicate page or an unknown dependency stops the build with a named error.

To add a custom module in a fork, create `modules/<id>/module.nix` and `modules/<id>/pages/<file>.md`, then add the id to a set's `modules` list or pass it to `lib.mkManual` or `lib.mkBook`:

```nix
lib.mkManual {
  pkgs = ...;
  title = "My Ojuny Manual";
  modules = [ "core" "my-module" ];
}
```

Module pages are copied into the composed book under their module id. Relative links are checked by the repository's link check; only link to files in the same module or use `https://` URLs. The flake checks validate module manifests and pages, generated summaries, relative links, the full manual, and every configured set and book.

## Limits

- The package and launcher checks pass, but the TTY reader has not been run in a live terminal session; the recorded check uses stub `fzf` and `bat` binaries.
- The offline book covers only the modules and sets configured in the build. A custom module or set is included only when its module id is present and its pages are listed in the manifest.
- Repository links and the project site require network access. The HTML book is built by `mdbook` with its normal browser assets and navigation.
- The offline package does not bundle a browser. `--gui` relies on `xdg-open` or `$BROWSER` and prints the index path when neither opens.
- The TTY reader needs `fzf` and `bat` and uses their colors and key bindings. The manual does not configure either tool.
- `--serve` needs `python3`, binds only to `127.0.0.1`, and runs in the foreground until interrupted.
- The book alone requires `mdbook` on `PATH` and writes to `book/`.
- The release flake tarball contains packages only and does not expose the module catalog, sets or builders.

## Sources

- [ojuny-manual README](https://github.com/ojuny-project/ojuny-manual#readme)
- [Launcher script](https://github.com/ojuny-project/ojuny-manual/blob/main/bin/ojuny-manual)
- [Flake outputs and checks](https://github.com/ojuny-project/ojuny-manual/blob/main/flake.nix)
- [Module set resolver and summary builder](https://github.com/ojuny-project/ojuny-manual/blob/main/nix/module-set.nix)
- [Preconfigured manual sets](https://github.com/ojuny-project/ojuny-manual/blob/main/nix/sets.nix)
- [Book and manual builders](https://github.com/ojuny-project/ojuny-manual/blob/main/nix/manual.nix)
- [Ojuny template flake module contract](https://github.com/ojuny-project/ojuny-template/blob/main/docs/12-flake-module-contract.md)
