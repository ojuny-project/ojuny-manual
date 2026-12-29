# Commands

> Status: the command table is the implemented surface of `ojuny` and `ojuny-patches` 0.1.0. Both binaries build and their tests pass in the owning repository; live-session use is not recorded and no tagged release exists.

## What this covers

The top-level `ojuny` commands, every category and its commands, bare-category defaults, the `ojuny-patches` command set, and how to discover and complete commands. The man pages carry the full option and environment reference; this page is the map, not a replacement for `man ojuny` and `man ojuny-patches`.

The `ojuny CLI` page in this module covers installation, versions, and the shared exit-code, JSON, and discovery rules.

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
| `vpn` | `status`, `list`, `up <name>`, `down <name>`, `import <file> [--dir <path>]` | Prints active VPNs. `import` copies a `.conf` into the WireGuard watch directory; directory precedence is on the `Networking` page in the `networking` module. |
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

`ojuny-patches` accepts `--flake <path>` to override the local repository, `--yes` to skip prompts, and `-h`/`--help` and `-V`/`--version`. User and root rules are on the `Patches` page in the `patches` module.

| Command | Usage | Behavior |
| --- | --- | --- |
| `sync` | `sync [repo]` | Clone missing repositories or run a fast-forward pull on existing ones. `repo` matches a URL or cache directory name. Uses a cache lock. |
| `list` | `list available\|installed` | Print aligned `ID`, `NAME` and `SOURCE` or `STATUS` columns. `available` reads synced repository caches; `installed` reads `patch-*.nix` in the local patch directory. |
| `configure` | `configure <local_repository\|patch_directory> <value>` | Persist one path setting in `$XDG_CONFIG_HOME/ojuny/patches.conf`; an empty value exits 2. |
| `repo` | `repo list\|add <url>\|remove <url>` | Manage the repository list in `$XDG_CONFIG_HOME/ojuny/repos.list`. Whitespace is rejected with exit 2, an existing URL exits 6, and removing prompts, deletes its cache, and leaves installed patches in place. |
| `install` | `install <pattern>` | Install a registry patch and its missing dependencies; lifecycle rules are on the `Patches` page in the `patches` module. |
| `remove` | `remove <pattern>` | Remove an installed patch; safe removal order is on the `Patches` page in the `patches` module. |
| `info` | `info <pattern>` | Print metadata, repository, commit, patch path and install state for a registry match, or basic facts for an installed-only file. |
| `reinstall` | `reinstall <pattern>` | Reinstall an installed patch from the registry; see the `Patches` page in the `patches` module. |

A pattern can be an exact ID, an ID without the `patch-` prefix, or a case-insensitive extended regular expression matched against both the full ID and the unprefixed name. Several matches print the candidates and exit 6. The patch lifecycle, dependencies, repository layout, module shape and security notes are covered in the Patches chapter and `man ojuny-patches`.

## Exit codes and output

Both programs use the shared exit-code vocabulary and JSON envelope documented on the `ojuny CLI` page in this module. Human output uses aligned tables and color on a TTY unless `--no-color`, `NO_COLOR` or `CLICOLOR=0` disables it. Patch conflict and validation handling is on the `Patches` page in the `patches` module.

## Limits

- The implemented surface is what the installed 0.1.0 binary lists. Older notes that name a category or command absent from `ojuny help` describe a different revision or a designed command that is not implemented.
- Patch copy, enable, remove and third-party stack limits are on the `Patches` page in the `patches` module.

## Sources

- [ojuny CLI reference](https://github.com/ojuny-project/ojuny-cli/blob/main/docs/cli-reference.md)
- [ojuny CLI command table](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-cli/lib/commands.tsv)
- [ojuny CLI README](https://github.com/ojuny-project/ojuny-cli#readme)
- [ojuny man page source](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-cli/man/ojuny.1.scd)
- [ojuny-patches man page source](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-patches-cli/man/ojuny-patches.1.scd)
- [ojuny-patches commands](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-patches-cli/lib/commands.sh)
- [ojuny-patches installer](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-patches-cli/lib/install.sh)
