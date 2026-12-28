# Commands

> Status: the command table is the implemented surface of `ojuny` and `ojuny-patches` 0.1.0. Both binaries build and their tests pass in the owning repository; live-session use is not recorded and no tagged release exists.

## What this covers

The top-level `ojuny` commands, every category and its commands, bare-category defaults, the `ojuny-patches` command set, and how to discover and complete commands. The man pages carry the full option and environment reference; this page is the map, not a replacement for `man ojuny` and `man ojuny-patches`.

Check the installed binaries:

```console
$ ojuny --version
ojuny 0.1.0
$ ojuny-patches --version
ojuny-patches 0.1.0
```

## Discovering commands

- `ojuny help` prints the top-level commands and categories.
- `ojuny help <category>` lists that category's commands, usage, aliases and default.
- `ojuny help <category> <command>` prints one command's usage, summary, class, backend and destructive flag.
- `ojuny <category> --help` and `ojuny <command> --help` show the same help through the global option.
- `ojuny commands` prints the human catalog; `ojuny commands --json` emits the machine-readable catalog with fields such as `kind`, `path`, `handler`, `usage`, `summary`, `class`, `backend`, `aliases`, `default` and `destructive`.
- `ojuny completions bash|zsh|fish` prints a completion script. The package installs all three. Dynamic completion covers VPN profiles, Wi-Fi networks, Bluetooth devices, settings pages, services, disks, flake inputs and generations.
- `man ojuny` and `man ojuny-patches` are installed with the packages.

Every command accepts `--json` and `--help`. The `--help` path exits before running a handler.

## Top-level commands

| Command | Usage | Behavior |
| --- | --- | --- |
| `status` | `status` | Compact system summary. Bare `ojuny` runs this. Uses schema 2 for `--json`. |
| `build` | `<input> [-- flags]` | Build one input through `nom`. |
| `shell` | `<input>... [-- flags]` | Open a shell with packages through `nom`. |
| `develop` | `[args...]` | Run `nom develop` with the arguments passed through. |
| `settings` | `[--list\|page]` | Launch `nix-settings-gui`, optionally on a page; `--list` scans pages. |
| `raw-settings` | `[--list\|<page>]` | Open the module for the first matching `@menu` page in an editor. |
| `notify` | `<summary> [body] [flags]` | Send a desktop notification through `dms notify`. |
| `print-agent-details` | | Print the agent guide and command map. |
| `print-system-details` | | Print the plaintext support bundle; `--json` emits a structured object. |
| `crashes` | `[entry\|latest]` | List or read coredumps, captured backend failures and Raven failures. |
| `commands` | | Print the command catalog. |
| `completions` | `<bash\|zsh\|fish>` | Print a completion script. |
| `help` | `[category] [command]` | Print help. |
| `version` | | Print the version; same output as `--version`. |

Build, shell and develop input resolution and flags are covered in [Build and rebuild](build-and-rebuild.md).

## Categories

A bare category runs its default. Use the category name; the only category aliases are `dms` and `shell`, both for `dux`.

| Category | Commands | Bare default and notes |
| --- | --- | --- |
| `bar` | `toggle`, `show`, `hide` | Toggles the bar. |
| `dock` | `status`, `toggle`, `autohide [on\|off\|toggle]` | Prints dock state. |
| `layout` | `set <layout> [variant]`, `current` | Prints the active layout. |
| `window` | `list`, `kill`, `focus <dir>`, `move <dir>`, `exchange <dir>`, `resize <dir>`, `fullscreen`, `maximize`, `float`, `float-all`, `minimize`, `restore`, `pin`, `overlay`, `detail`, `tag-special`, `toggle-special`, `group-leave`, `overview` | Lists clients. Uses `mmsg`. `kill` is marked destructive. |
| `workspace` | `current`, `view <id>`, `toggle <id>`, `move <id>`, `next`, `previous`, `next-client`, `previous-client` | Prints the active workspace. |
| `keymode` | `get`, `set <mode>` | Prints the current keymode. |
| `trackpad` | `status`, `on`, `off`, `toggle` | Prints state and devices. `on` and `off` compare a recorded state and toggle only when needed; the state can drift if a keybind toggles the trackpad. |
| `dispatch` | `<dispatcher> [arguments]` | Requires a dispatcher. Sends raw Mango dispatch through `mmsg`. |
| `dux` | `status`, `start`, `stop`, `restart`, `ipc <arguments>` | Prints Dux status. Aliases: `dms` and `shell`. |
| `dashboard` | `toggle`, `open <tab>`, `close` | Toggles the dashboard. |
| `island` | `status`, `open <activity>`, `show <activity>`, `cycle`, `move <x> <y>`, `center <x> <y>` | Prints island state. |
| `spotlight` | `toggle`, `open`, `close`, `query <text>` | Toggles spotlight. |
| `toggle` | `list`, `night [on\|off\|toggle]`, `idle [on\|off\|toggle]`, `dnd [on\|off\|toggle]`, `lockscreen`, `screensaver` | Lists toggle states. `lockscreen` locks the active graphical session through `loginctl`. `screensaver` starts the lock-screen screensaver. |
| `clipboard` | `open`, `clear`, `echo`, `copy <text>`, `history`, `search <text>` | Opens the panel. `echo` prints current clipboard text. The clipboard still follows the session. |
| `notepad` | `open`, `toggle` | Opens notepad. |
| `keybinds` | `open`, `list`, `show <provider>`, `count [provider]` | Opens the viewer. `show` prints the raw provider list; `count` is the authoritative bind total. The `SUPER+K` cheatsheet is grouped and collapses numeric keys, so its row count can be lower. |
| `capture` | `menu`, `region`, `full`, `window`, `scroll`, `text`, `qr`, `edit [target]`, `toolbar` | Opens the screenshot menu. `text` uses OCR helpers, `qr` reads QR payloads, `edit` uses satty. Helpers must be on `PATH`. |
| `sound` | `current`, `list [inputs\|outputs]`, `input <id>`, `output <id>`, `volume <value>`, `micvolume <value>`, `mute [on\|off\|toggle]`, `micmute [on\|off\|toggle]` | Prints current audio state through `wpctl`. |
| `media` | `status`, `play`, `pause`, `play-pause`, `next`, `previous`, `stop`, `volume <value>` | Prints playback status through `playerctl`. |
| `display` | `list`, `current`, `brightness [get\|set <value>\|up\|down]` | Lists outputs through the Dux session. |
| `network` | `status`, `list`, `connect <name>`, `disconnect <device>`, `enable`, `disable` | Prints NetworkManager status. |
| `wifi` | `status`, `list`, `scan`, `connect <ssid> [password]`, `disconnect`, `enable`, `disable` | Prints Wi-Fi status. `connect` accepts an optional password argument. |
| `modem` | `status [modem]`, `list`, `enable <modem>`, `disable <modem>`, `connect <modem> <apn>`, `disconnect <modem>` | Prints modem status through `mmcli`. |
| `bluetooth` | `status`, `list`, `scan [on\|off]`, `power [on\|off]`, `pair <mac>`, `connect <mac>`, `disconnect <mac>`, `trust <mac>`, `remove <mac>` | Prints adapter status. `remove` is marked destructive. |
| `radio` | `list`, `wifi [on\|off]`, `bluetooth [on\|off]` | Lists radios through `rfkill`. |
| `vpn` | `status`, `list`, `up <name>`, `down <name>`, `import <file> [--dir <path>]` | Prints active VPNs. `import` copies a `.conf` into the WireGuard watch directory: `--dir`, `OJUNY_WIREGUARD_DIR`, `ojuny.vpn.wireguard.directory`, then `~/.config/ojuny/wireguard`. |
| `disk` | `list`, `mount <device>`, `unmount <device>`, `eject <device>` | Lists block devices. Mount, unmount and eject use `udisksctl`; `eject` is destructive. |
| `system` | `status`, `battery`, `lock`, `logout`, `suspend`, `hibernate`, `reboot`, `shutdown` | Prints a system summary. Power and session actions use `loginctl` and `systemctl`; logout, reboot and shutdown are destructive. |
| `input` | `type <text>`, `key <combo>`, `click [left\|right\|middle]`, `move <x> <y>`, `scroll <up\|down\|left\|right> [amount]` | Requires a subcommand. Typing and keys use `wtype`; pointer actions use `ydotool`. |
| `run` | `<application> [arguments]`, `--shell <command>` | Requires an argument. Launches through Mango. |
| `flake` | `status`, `update <input>...`, `validate`, `build [--serial]`, `activate [--boot\|--now]`, `rollback [generation]`, `generations`, `gc [--dry-run]`, `option <path>` | Prints flake context and patch state. Persistent. |
| `rebuild` | `switch`, `boot`, `test`, `rollback [generation]` | Defaults to `switch`. Persistent. |
| `service` | `list`, `status <name>`, `start <name>`, `stop <name>`, `restart <name>`, `reload <name>`, `enable <name>`, `disable <name>` | Lists services. Uses the user scope unless running as root or `--system` is passed. |
| `logs` | `[unit]` with `--follow`, `--since <time>`, `--lines <n>`, `--system` | Shows the last 50 user journal lines when no options are given. |
| `secureboot` | `status`, `list`, `verify`, `sign <file>`, `sign-all`, `bundle`, `enroll`, `create-keys`, `reset` | Prints Secure Boot status through `sbctl`. Mutating commands require root; `enroll`, `create-keys` and `reset` are destructive. |
| `multiboot` | `status`, `rescan` | Prints other operating systems from the rEFInd helper manifest. `rescan` requires root. |
| `recovery` | `status`, `rebuild` | Prints recovery UKI state. `rebuild` requires root. |
| `bootorder` | `status`, `fix` | Prints firmware boot order through `efibootmgr`. `fix` requires root. |
| `doctor` | `check`, `crashes`, `boot` | Runs `check`. Diagnostics only; does not repair. |
| `ipc` | `path`, `status`, `call <method> [args...]`, `watch <topic>`, `serve`, `session` | Prints IPC status. `session` is internal. |
| `debug` | `status`, `on`, `off`, `tail [--lines N]`, `clear` | Prints debug logging state. |

Classes and destructive flags are visible in `ojuny commands --json` and in `ojuny help <category> <command>`. A command marked destructive still uses the same exit codes; `--yes` suppresses prompts where a handler supports confirmation, and IPC requires `"confirm": true`.

## `ojuny-patches` commands

`ojuny-patches` accepts `--flake <path>` to override the local repository, `--yes` to skip prompts, and `-h`/`--help` and `-V`/`--version`. It refuses to run as root or under `sudo` and exits 2, because the flake and configuration belong to the invoking user.

| Command | Usage | Behavior |
| --- | --- | --- |
| `sync` | `sync [repo]` | Clone missing repositories or run a fast-forward pull on existing ones. `repo` matches a URL or cache directory name. Uses a cache lock. |
| `list` | `list available\|installed` | Print aligned `ID`, `NAME` and `SOURCE` or `STATUS` columns. `available` reads synced repository caches; `installed` reads `patch-*.nix` in the local patch directory. |
| `configure` | `configure <local_repository\|patch_directory> <value>` | Persist one path setting in `$XDG_CONFIG_HOME/ojuny/patches.conf`. |
| `repo` | `repo list\|add <url>\|remove <url>` | Manage the repository list in `$XDG_CONFIG_HOME/ojuny/repos.list`. Adding an existing URL exits 6; removing prompts and deletes its cache. |
| `install` | `install <pattern>` | Copy one module and its missing dependencies into the flake and stage it with `git add`. Does not enable or rebuild. |
| `remove` | `remove <pattern>` | Confirm, delete the installed module and stage the removal. |
| `info` | `info <pattern>` | Print metadata, repository, commit, patch path and install state. |
| `reinstall` | `reinstall <pattern>` | Remove an installed copy and install it from the registry again. |

A pattern can be an exact ID, an ID without the `patch-` prefix, or a case-insensitive extended regular expression matched against both the full ID and the unprefixed name. Several matches print the candidates and exit 6. Dependency IDs are always exact. The patch lifecycle, dependencies, repository layout, module shape and security notes are covered in the Patches chapter and `man ojuny-patches`.

## Exit codes and output

Both programs share the exit-code vocabulary:

| Code | Meaning |
| ---: | --- |
| 0 | Success |
| 2 | Usage error |
| 3 | Missing dependency |
| 4 | Backend failure (`ojuny`; `ojuny-patches` does not list it in its man page) |
| 5 | Validation failure |
| 6 | Conflict or dependency cycle |

`--json` emits one document on stdout; details and examples are in [ojuny CLI](ojuny.md). Human output uses aligned tables and color on a TTY unless `--no-color`, `NO_COLOR` or `CLICOLOR=0` disables it. Backend failures with no stdout print `ojuny: <command> failed (exit N)` to stderr.

## Limits

- The implemented surface is what the installed 0.1.0 binary lists. Older notes that name a category or command absent from `ojuny help` describe a different revision or a designed command that is not implemented.
- Optional patch stacks such as Flatpak, Docker, libvirt and development are not part of the core `ojuny` categories. Manage them through their patch pages.
- DMS session commands require a running Mango and Dux session. Power, service and session commands can prompt through polkit and are not meant for a root shell.
- `ojuny-patches` copies files only. It never enables a patch, verifies a patch review, or rebuilds; those remain explicit steps.
- No tagged release exists. Pin a commit when the command surface must be stable. Disk and memory use are not measured.

## Sources

- [ojuny CLI reference](https://github.com/ojuny-project/ojuny-cli/blob/main/docs/cli-reference.md)
- [ojuny CLI command table](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-cli/lib/commands.tsv)
- [ojuny CLI README](https://github.com/ojuny-project/ojuny-cli#readme)
- [ojuny man page source](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-cli/man/ojuny.1.scd)
- [ojuny-patches man page source](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-patches-cli/man/ojuny-patches.1.scd)
- [ojuny-patches commands](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-patches-cli/lib/commands.sh)
- [ojuny-patches installer](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-patches-cli/lib/install.sh)
