# Build and rebuild

> Status: the flake, build helper and rebuild commands are implemented in `ojuny` 0.1.0. The owning repository marks the build and rebuild paths untested on a live system, and no tagged release exists.

## What this covers

The `ojuny flake` category, the `ojuny rebuild` category and its switch, boot, test and rollback forms, the `ojuny build`, `ojuny shell` and `ojuny develop` wrappers over `nom`, input resolution, flags and failure behavior. It does not cover the settings menu or patch lifecycle.

Check the installed binaries first:

```console
$ ojuny --version
ojuny 0.1.0
$ ojuny-patches --version
ojuny-patches 0.1.0
```

## Flake context and discovery

Every flake command and every rebuild resolves the flake path in this order: `--flake`, `OJUNY_FLAKE`, `/etc/ojuny/flake-path`, `flake_path` in `~/.config/nix-settings-gui/config.json`, the current Git root containing `flake.nix`, then `~/repos/nix-flake`. The host comes from `--host` or `OJUNY_HOST`, then the only `nixosConfigurations` entry, then the current hostname when it matches an entry. A missing path or ambiguous host exits 5 with a hint.

Flake commands print a context block with the flake path, host, Git branch and short revision with `clean` or `dirty`, Nix version, input short revisions and result:

```text
ojuny flake context
  flake:  /home/user/repos/nix-flake
  host:   hostname
  git:    main @ abc1234 (clean)
  nix:    2.x
  inputs: nixpkgs abc1234,home-manager def5678
  result: ok
```

The block starts with `result: pending` for commands that run work and ends with `ok` or `failed`. `ojuny flake status` and `ojuny rebuild` also print the patch state: whether `ojuny.patches` is enabled, disabled or unknown, and the patch module names found under the flake's nixos and homeManager outputs. `ojuny flake validate` prints the patch state after the context and adds a `failed:` line naming the step that failed.

## `ojuny rebuild`

`ojuny rebuild` builds the resolved host and pipes the output through `nom`. It requires `nom` on `PATH` or at `/run/current-system/sw/bin/nom`; a missing `nom` exits 3. It checks that the host matches the current hostname unless `--host` or `OJUNY_HOST` was set, and exits 5 with a hint when it does not.

| Command | Effect |
| --- | --- |
| `sudo ojuny rebuild` | Build and switch the running system now. This is the default and is the same as `sudo ojuny rebuild switch`. |
| `sudo ojuny rebuild switch` | Build and activate the configuration on the running system. |
| `sudo ojuny rebuild boot` | Build and make the new generation the default at the next boot. The running system is not changed. |
| `sudo ojuny rebuild test` | Build and activate until the next reboot. |
| `sudo ojuny rebuild rollback [generation]` | Roll back to the previous generation or an explicit generation. Requires root. |

The rebuild command does not reload the desktop session or hold the terminal open after it finishes. When a rebuild is started from `nix-settings-gui`, the GUI owns the session reload, the splash and the terminal pause. From a terminal, reboot or reload the session yourself when the change needs it.

The CLI never calls `sudo` itself. Prefix rebuilds with `sudo` on a normal desktop login; without root the underlying activation fails, and the CLI reports a backend failure. A root-only environment without sudo can run it as root, but the CLI resolves the invoking user's home from `SUDO_USER` when available, so run it from the user's session or pass `--flake` explicitly.

### Dry run

`ojuny rebuild --dry-run` prints the planned rebuild pipeline to stderr and exits 0 without building or switching. The output names the resolved flake and host. The dry-run behavior is implemented inside the rebuild executor.

## `ojuny flake`

`ojuny flake` handles flake updates, validation, host builds, activation, rollback, generations, garbage collection and option lookup. The bare category runs `status`.

| Command | Effect |
| --- | --- |
| `ojuny flake status` | Print the context block and patch state. Read-only. |
| `ojuny flake update <input>...` | Update one or more named lock inputs. At least one input is required or the command exits 2 with `ojuny flake update nixpkgs` as the hint. Updates run in order and stop at the first failure. It updates the lock file only; it does not build or activate. |
| `ojuny flake validate` | Run flake checks, then a dry build of the selected host. It prints context and patch state, names the failed step on failure and returns nonzero. It does not switch and creates no new generation. |
| `ojuny flake build [--serial]` | Build the host configuration without activating it. `--serial` limits the build to one job at a time for memory headroom. Prints context and result. |
| `sudo ojuny flake activate [--boot\|--now]` | Activate the host. Defaults to `--boot`, which makes the new generation the boot default without touching the running system. `--now` switches the running system. Requires root; an unprivileged run exits 5 and prints a sudo hint. |
| `sudo ojuny flake rollback [generation]` | Roll back to the previous generation or an explicit generation. Requires root. |
| `ojuny flake generations` | List system generations. |
| `sudo ojuny flake gc [--dry-run]` | Collect garbage for the system profile. Requires root. Without `--dry-run` it deletes old generations as part of collection; `--dry-run` only reports. |
| `ojuny flake option <path>` | Read one NixOS option value. Requires the option path. |

The boot and immediate activation modes are flags on `activate`: `ojuny flake activate --boot` and `ojuny flake activate --now`. Notes that write `ojuny flake activate-boot` or `ojuny flake activate-now` refer to an older spelling; 0.1.0 accepts the flag form shown here.

`ojuny flake activate --boot` is the safer step after an uncertain input update: the new generation becomes the default on the next boot and the running system stays on the working generation until you reboot. Use `sudo ojuny rebuild` or `sudo ojuny flake activate --now` only when you want the running system switched immediately.

### Rollback

`ojuny rebuild rollback` and `ojuny flake rollback` share the same implementation. Without a generation argument and with a terminal attached, the command prompts for one of three targets:

1. The previous generation.
2. The booted generation.
3. A number of generations back.

Without a terminal and without a generation argument, it exits 5 with a hint to pass a generation number, for example `sudo ojuny flake rollback 5`. An explicit generation must be numeric; any other value exits 2. The explicit path selects that generation in the system profile and activates it. The previous-generation path passes the configured flake and host to the rollback mode of the host rebuild.

## Build, shell and develop helpers

`ojuny build`, `ojuny shell` and `ojuny develop` are thin wrappers over `nom`. A missing `nom` exits 3. `ojuny build` takes exactly one input; `ojuny shell` takes one or more; `ojuny develop` passes its arguments to `nom develop`.

```sh
ojuny build nixpkgs#hello
ojuny shell zsh fzf ncdu
ojuny develop
ojuny build nixpkgs#hello -- --no-link
```

### Input resolution

For `build` and `shell`, inputs resolve as follows:

- A full flake reference or path containing `#`, `:`, `./`, `../` or a leading `/` is used unchanged.
- `owner/repo` becomes `github:owner/repo`.
- A name in the official Ojuny tools table uses that table entry, for example `ojuny-cli`, `ojuny-patches`, `ojuny-manual`, `ojuny-desktop`, `ojuny-installer`, `nix-settings-gui`, `nix-regedit`, `nix-shell-gui` or `dux-shell`.
- Any other bare name in `ojuny build` becomes `nixpkgs#name`.
- Any other bare name in `ojuny shell` resolves through the discovered flake's `legacyPackages` package set for the current system when that output exists. If the flake has no `legacyPackages` for the system, the CLI reads the flake's locked `nixpkgs` input from `flake.lock` and uses that revision without overlays. If neither is available, the name falls back to `nixpkgs#name`.

The shell helper detects the system from `uname -m` (`x86_64` or `aarch64`) and adds `-linux`. Flake discovery uses the same order as the flake category.

### Flags

Extra flags for `nom` are forwarded after `--` or after the inputs. In `ojuny build` and `ojuny shell`, once a token starting with `-` is seen, subsequent tokens are treated as flags for `nom` rather than as additional package inputs. `ojuny develop` passes all remaining arguments straight to `nom develop`; use `--` to separate flags that would otherwise be parsed as global `ojuny` options.

`--dry-run` prints the resolved `nom` command without running it where the helper goes through the CLI executor. `--verbose` prints the resolved argv to stderr.

## Limits

- No live build or reboot transcript is recorded in the owning repositories. The flake, rebuild and `nom` wrappers are described from their scripts and tests.
- `--dry-run` is honored by `rebuild` and by steps that go through the CLI executor. `flake update`, `validate`, `build` and `activate` call Nix directly and can still execute under `--dry-run`; pass `--yes` only where prompted, and do not treat `--dry-run` as a guarantee for those handlers.
- `ojuny rebuild` builds through `nom` and does not reload the desktop session. A switched system can keep the previous session state until logout or reload; the settings GUI handles its own reload path.
- System mutations require root. The CLI prints a sudo hint instead of escalating. Rollback without a generation needs a terminal; non-interactive callers must pass the generation number.
- An unreviewed or failing configuration is not rolled back automatically. `rebuild boot` and `activate --boot` keep the running system on the old generation until reboot; choose a boot-mode rebuild when you need that escape route.
- One flake describes one host. Host selection can match the current hostname only; pass `--host` for another configuration in the same flake.
- Disk and memory use are not measured. `--serial` limits build jobs for the host build but other processes still use memory.

## Sources

- [ojuny-cli README](https://github.com/ojuny-project/ojuny-cli#readme)
- [ojuny user guide](https://github.com/ojuny-project/ojuny-cli/blob/main/docs/user.md)
- [ojuny man page source](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-cli/man/ojuny.1.scd)
- [rebuild implementation](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-cli/lib/subtrees/rebuild.sh)
- [flake implementation](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-cli/lib/subtrees/flake.sh)
- [nom wrappers and input resolution](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-cli/lib/subtrees/nom.sh)
- [Nix command helpers](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-cli/lib/nix.sh)
- [Official tool table](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-cli/lib/official.tsv)
