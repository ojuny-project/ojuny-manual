# ojuny CLI

> Status: both programs are version 0.1.0 and the core surface is implemented. The owning repository marks the build, install and live-session paths untested for its current revision, and no tagged release exists.

## What this covers

The two Ojuny command line programs, `ojuny` and `ojuny-patches`: how they are installed, how `ojuny` resolves the flake and host, the global options, runtime versus persistent commands, JSON and exit codes, settings and raw-settings, diagnostics, doctor and the local IPC bridge. Category and command listings live in [Commands](commands.md); flake, build and rebuild workflows live in [Build and rebuild](build-and-rebuild.md).

## The two programs

`ojuny` is the main imperative and status command. It wraps the tools that already own each feature, such as MangoWM (`mmsg`), Dux Modular Shell (`dms`), NetworkManager (`nmcli`), ModemManager (`mmcli`), BlueZ (`bluetoothctl`), `rfkill`, WirePlumber (`wpctl`), `playerctl`, `udisksctl`, `systemctl`, `loginctl`, `journalctl`, `sbctl`, `upower`, `wtype`, `ydotool`, `nix` and the host rebuild tooling. It does not store configuration and does not edit Nix files; persistent changes go through the settings GUI or `raw-settings`.

`ojuny-patches` is the git-backed patch manager. It clones or updates patch repositories, reads their metadata and copies one patch module at a time into the local flake. It does not enable the patch or rebuild. The patch workflow is covered in its own chapter and in `man ojuny-patches`.

## Install

The Ojuny template installs both binaries system-wide through its package list (`ojuny-cli` and `ojuny-patches-cli` from the `ojuny-cli` flake input). They also carry man pages and bash, zsh and fish completion files.

To run a checkout without installing it, use Nix temporary execution:

```sh
nix shell github:ojuny-project/ojuny-cli#ojuny-cli -c ojuny --help
nix shell github:ojuny-project/ojuny-cli#ojuny-patches-cli -c ojuny-patches --help
```

Check the versions and open the manuals:

```console
$ ojuny --version
ojuny 0.1.0
$ ojuny-patches --version
ojuny-patches 0.1.0
$ man ojuny
$ man ojuny-patches
```

The version is injected by the package wrapper. `ojuny version` prints the same line as `ojuny --version`. If `man ojuny` finds no entry, check that `$XDG_DATA_DIRS` includes the package prefix that provides the man page.

## Requirements and session limits

- Linux and NixOS for the system categories, flake commands, rebuild, Secure Boot, recovery and firmware boot order.
- A running MangoWM and Dux Modular Shell session for `bar`, `dock`, `layout`, `window`, `workspace`, `keymode`, `trackpad`, `dispatch`, `dux`, `dashboard`, `island`, `spotlight`, `toggle`, `clipboard`, `notepad`, `keybinds`, `capture`, `display`, `settings` and `run`.
- `dms` and `mmsg` come from the running desktop session, not from `ojuny-cli`. They are not on the login or SSH `PATH`. Commands that need them exit 3 with a session hint.
- NetworkManager, ModemManager, BlueZ, PipeWire/WirePlumber, `playerctl`, `udisks2`, `upower`, systemd, `sbctl`, `wtype`, `ydotool`, `socat`, `jq`, `git`, `nix`, `nix-settings-gui` and the Ojuny screenshot helpers for the matching categories.
- Power and session commands call `systemctl` and `loginctl`. Polkit may ask for authentication; running them from a root shell is not the supported context.
- Disk and memory use are not measured.

## Invocation and options

`ojuny` accepts a top-level command or a category followed by a command:

```sh
ojuny [options] <category> [command] [arguments]
ojuny [options] <command> [arguments]
```

With no arguments it runs `status`. A bare category runs its default command, such as `ojuny dux` printing status, `ojuny keybinds` opening the viewer, `ojuny vpn` printing VPN status, `ojuny flake` printing context and `ojuny rebuild` switching the system.

Global options are parsed from anywhere before `--`:

| Option | Effect |
| --- | --- |
| `-h`, `--help` | Show help for the category or command. |
| `-V`, `--version` | Print the version and exit. |
| `--json` | Emit one JSON document on stdout. |
| `--quiet` | Suppress decoration and print the primary value where supported. |
| `--verbose` | Print the resolved backend argv to stderr. |
| `--no-color` | Disable color. `NO_COLOR` and `CLICOLOR=0` also disable it. |
| `--yes`, `-y` | Do not prompt. |
| `--dry-run` | Print the backend argv and do not execute where the handler uses the CLI executor. |
| `--system` | Use the system `systemctl` or `journalctl` scope. |
| `--flake` <path> | Use this flake. |
| `--host` <name> | Use this NixOS configuration. |

## Runtime and persistent behavior

Most commands change the running session only. A reload, logout or rebuild can discard the change. Use the settings menu for values that must survive:

```sh
ojuny settings
ojuny settings displays
ojuny raw-settings displays
```

`ojuny settings` launches `nix-settings-gui`. The optional page argument is passed as `--page`; the README describes it as a regular expression matched by the GUI. `ojuny settings --list` scans the flake for `@menu` declarations and prints the page and file table without starting the GUI.

`ojuny raw-settings <page>` scans the flake for `@menu` declarations and opens the first matching module in `$VISUAL`, then `$EDITOR`, then `nano`. It opens at most one file. Matching is case-insensitive and treats spaces, hyphens and underscores as equivalent; an exact match on the display name, file stem or path wins before a substring match. `ojuny raw-settings --list` prints the aligned page and file table, and `--json` returns page/file data. An unknown page lists the available pages and exits 5. With `--json`, a page lookup reports the matched page and file without launching the editor.

The `flake` and `rebuild` categories are the exceptions to runtime-only behavior. They update the locked inputs or the installed system, while `settings` and `raw-settings` edit persistent configuration. Everything else, including `network`, `sound`, `display`, `bluetooth`, `vpn`, `bar`, `dock` and `toggle`, acts on the live system.

## Flake and host discovery

The flake path is resolved in this order:

1. `--flake <path>` (stored as `OJUNY_FLAKE` by the argument parser).
2. `OJUNY_FLAKE` in the environment.
3. The first line of `/etc/ojuny/flake-path`, the projection of `ojuny.repoPath` from the installed system.
4. `flake_path` in `~/.config/nix-settings-gui/config.json` (using the invoking user's home when run under sudo).
5. The current Git repository root, if it contains `flake.nix`.
6. `~/repos/nix-flake`, if it contains `flake.nix`.

If no path has a `flake.nix`, commands that need the flake fail with a validation error and a hint to pass `--flake` or set `OJUNY_FLAKE`.

The host is resolved from `--host` or `OJUNY_HOST` first. Otherwise the CLI evaluates `nixosConfigurations` in the flake: a single host is used directly, the current hostname is used when it matches one of several hosts, and otherwise the command fails with the list of available hosts and a hint to pass `--host`. `ojuny rebuild` also rejects a host that does not match the current hostname when neither `--host` nor `OJUNY_HOST` was set.

## Exit codes

| Code | Meaning |
| ---: | --- |
| 0 | Success |
| 2 | Usage error |
| 3 | Missing dependency |
| 4 | Backend failure |
| 5 | Validation failure |
| 6 | Conflict |

A missing backend command exits 3 rather than falling back to another tool. When a handler fails without printing anything, the CLI prints `ojuny: <command> failed (exit N)` to stderr and exits 4. Validation failures include missing flake or host, refusing destructive operations without root and unmatched settings pages. `ojuny-patches` documents 0, 2, 3, 5 and 6; its pattern conflicts and dependency cycles exit 6 and missing dependencies or invalid patches exit 5.

## JSON

Every command accepts `--json`. The envelope is one document on stdout with no color and no diagnostics; stderr keeps errors.

Success:

```json
{"schema":1,"command":"network.status","ok":true,"data":{},"meta":{}}
```

Failure:

```json
{"schema":1,"command":"vpn.up","ok":false,"error":{"code":3,"message":"...","hint":"..."}}
```

`ojuny status --json` uses schema 2. Its data keeps the plaintext fields and structures `network`, `audio` and `shell`:

```json
{
  "schema": 2,
  "command": "status",
  "ok": true,
  "data": {
    "network": {"state": "connected", "wifi": "enabled"},
    "audio": {"volume": 0.4, "muted": false},
    "shell": {"state": "running", "version": "dms 1.0.0"}
  }
}
```

`network.state` comes from NetworkManager, `audio.volume` is the sink volume between 0 and 1, and `audio.muted` is a boolean. When no Dux session is on `PATH`, `shell` is `{"state":"unavailable","reason":"dms not on PATH"}`. When no sink exists, `audio.volume` and `audio.muted` are `null`. Handlers that return plain text are wrapped as `data.output` unless they emit their own schema object.

## Services and logs

`ojuny service` and `ojuny logs` use `systemctl --user` and `journalctl --user` unless the process runs as root. `--system` selects the system scope for read-only checks; mutating a system service from an unprivileged process fails with a sudo hint. The CLI never calls `sudo` itself:

```sh
ojuny service status NetworkManager
sudo ojuny service restart NetworkManager
ojuny logs NetworkManager --since "10 min ago"
ojuny logs --system --lines 100
```

`ojuny system lock` and `ojuny toggle lockscreen` call `loginctl lock-session` for the active graphical session, including over SSH. Without a graphical session they exit 5 with a hint. `ojuny toggle screensaver` is the separate lock-screen screensaver command.

## Diagnostics and doctor

```sh
ojuny doctor
ojuny doctor check
ojuny doctor crashes
ojuny doctor boot
```

`doctor` without a command runs `doctor check`. The check prints:

- the resolved flake and host, or `unknown` when resolution fails;
- whether `$XDG_CONFIG_HOME/dms` exists, and a note when the legacy `$XDG_CONFIG_HOME/DankMaterialShell` directory is present;
- a session summary;
- availability of expected backend tools. Missing `dms` and `mmsg` are labeled `missing (no graphical session)`;
- the patch switch state and the patch modules found in the flake.

It sets a nonzero exit when a check fails and does not repair anything. `doctor crashes` lists coredumps through `coredumpctl`; `doctor boot` prints the boot-time summary and the top fifteen blame entries.

Related diagnostics:

- `ojuny print-system-details` prints a plaintext support bundle with flake, host, kernel, hardware, desktop and window manager, session, backend versions, patch state, paths, debug tail, failed units and a short journal tail.
- `ojuny crashes` partitions `coredumpctl` output, captured backend failures and Raven launch failures into separate sections. `crashes latest` shows the newest entry, `crashes <entry>` prints details, and `crashes R<n>` reads a Raven failure. Validation failures are not recorded as crashes.
- `ojuny debug on|off|status|tail|clear` controls logging at `$XDG_STATE_HOME/ojuny/debug.log`. Logged lines redact passwords, PSKs, private keys and tokens, and the log rotates at about 1 MiB.
- `ojuny print-agent-details` prints the layout, rules, exit codes, JSON envelope and command map for an agent.

## Local IPC

`ojuny ipc` exposes a local Unix socket at `$XDG_RUNTIME_DIR/ojuny/ipc.sock` speaking newline-delimited JSON.

| Command | Behavior |
| --- | --- |
| `ojuny ipc path` | Print the socket path. |
| `ojuny ipc status` | Print the socket path and `listening` or `stopped`. |
| `ojuny ipc call <method> [args...]` | Send one method request and print the response. |
| `ojuny ipc watch <topic>` | Subscribe to a topic and stream changed values. |
| `ojuny ipc serve` | Create the directory and run the `socat` listener. |
| `ojuny ipc session` | Internal per-connection handler run by the listener. |

Requests use `schema: 1`, an `id`, `method` and `args`. Destructive methods require `"confirm": true` over IPC; `ipc` and `ipc.*` methods cannot be called over IPC. Watch topics are `status`, `network`, `wifi`, `bluetooth`, `audio`, `media`, `vpn`, `battery`, `dnd` and `night`; events are emitted only when the polled value changes.

The package installs `share/systemd/user/ojuny-ipc.service`. Enable and start it as your user:

```sh
systemctl --user enable --now ojuny-ipc.service
```

`ipc call` and `ipc watch` require `socat` and an existing socket; a missing socket exits 3 with a hint to start the service.

## Limits

- The core surface is implemented, but the owning repository marks install, build and live-session paths untested for this revision. Optional patch stacks such as Docker, Flatpak, libvirt and development are outside the core command set and are managed by their patch pages.
- `dms` and `mmsg` exist only inside a running Mango and Dux session. A command that needs them fails with exit 3 outside that session.
- Runtime commands are not configuration. A reload, logout or rebuild can discard them; use `ojuny settings` or `ojuny raw-settings` for persistent values.
- The CLI never escalates to root. System mutations require prefixing `sudo`; unprivileged attempts fail with a sudo hint. Power and session commands depend on polkit and a user session.
- `--dry-run` and `--verbose` are honored where a handler runs through the CLI executor. Some flake handlers call Nix directly and may still execute; check them before relying on a dry run.
- No tagged release exists, so pin the repository commit when a stable reference is needed. Disk and memory use are not measured.

## Sources

- [ojuny-cli README](https://github.com/ojuny-project/ojuny-cli#readme)
- [ojuny user guide](https://github.com/ojuny-project/ojuny-cli/blob/main/docs/user.md)
- [ojuny CLI reference](https://github.com/ojuny-project/ojuny-cli/blob/main/docs/cli-reference.md)
- [ojuny man page source](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-cli/man/ojuny.1.scd)
- [ojuny-patches man page source](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-patches-cli/man/ojuny-patches.1.scd)
- [Flake discovery and argument parsing](https://github.com/ojuny-project/ojuny-cli/blob/main/src/lib/discovery.sh)
- [Settings and raw-settings](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-cli/lib/settings.sh)
- [Doctor diagnostics](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-cli/lib/subtrees/doctor.sh)
- [IPC bridge](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-cli/lib/ipc.sh)
- [Template system configuration backend](https://github.com/ojuny-project/ojuny-template/blob/main/modules/backend/01-system/01-configuration-backend.nix)
