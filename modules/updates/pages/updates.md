# Updates and rollback

> Status: implemented in the template and tool sources. Commands, defaults and checker behavior are described from source and docs; no update, rollback or live check is recorded for this manual page.

## What this covers

How to update flake inputs by hand or with the optional GitHub workflow, validate and activate the result, use the repo-sync checker, run garbage collection with `nix-cleaner`, use the LAN cache, and return to an earlier generation. It does not cover merging upstream template changes or selecting package versions.

## How Ojuny updates

Ojuny does not update a running system automatically. Scheduled Nix jobs change the store without changing the running generation: garbage collection removes old paths, and store optimisation hard-links duplicate paths. Packages and flake inputs move when you update flake inputs; the template itself moves when you merge upstream into your fork.

Persistent configuration is the flake repository. Runtime commands from other tools are not updates and can be discarded by a reload or rebuild.

## Update flake inputs

Update one input with the CLI wrapper, which prints a context block with the flake path, host, Git revision, Nix version, input revisions, and result:

```sh
ojuny flake update nixpkgs
```

`ojuny flake update` requires at least one input name. To update every input at once with Nix directly:

```sh
nix flake update
```

`nix flake update nixpkgs` updates one input when using Nix directly. Updating a lock file does not change the running system until activation.

### Optional GitHub workflow

Ojuny templates ship `.github/workflows/update-flake-inputs.yml`, which is off by default. On a fork, open the repository on GitHub, select the workflow under Actions, and click **Enable workflow**. That enables the weekly schedule and the **Run workflow** button. No repository variable or local command is involved.

The schedule runs only in a fork; the template repository skips it, so upstream does not update itself. The workflow runs `nix flake update`, checks the result with `nix flake check --no-build`, and pushes a `flake-update/<run>` branch. It opens a pull request when GitHub Actions is allowed to create pull requests; otherwise the run summary prints the compare link. A pull request created by the workflow token needs one **Approve workflows to run** click before CI starts.

Merging the pull request changes only `flake.lock`; the running system changes at the next rebuild. GitHub disables the schedule after 60 days without repository activity. A fork that ran Actions before the workflow existed may start the schedule on the next pull; disable the workflow in Actions if that is not wanted.

## Validate, build, and activate

The CLI flake commands are:

```sh
ojuny flake validate
ojuny flake build
sudo ojuny flake activate --boot
```

`validate` runs `nix flake check` and a host dry build, and prints the patch switch and patch modules it found; it does not perform a full build. `build` builds the host configuration without activating it; `--serial` passes a single build job. `activate --boot` makes the new generation the default at the next boot; `activate --now` switches the running system immediately. Activation requires root.

The rebuild category is the other path:

```sh
sudo ojuny rebuild
sudo ojuny rebuild boot
sudo ojuny rebuild test
```

`sudo ojuny rebuild` defaults to `switch`, builds and activates the configuration. `sudo ojuny rebuild boot` builds and sets the next boot default while leaving the running system alone. `test` activates temporarily. The CLI prints the result and does not reload the session or hold the terminal; the settings window owns the session reload, splash and terminal pause when it starts a rebuild.

For a large update, prefer boot activation or `sudo ojuny rebuild boot`, then reboot and pick the new generation from the systemd-boot menu. A failed boot can then fall back to the previous generation.

## Repo-sync checker

`simple-nix-update-gui` and its daemon are a repo-sync checker, not a package updater. They check an installed system against the remote flake it was built from. The service is disabled by default in the template; enable it on the Updates page.

When enabled, the checker compares the active system path with the evaluated system derivation for the configured flake URI and host. A difference means an update exists. It does not read package versions.

The Updates page exposes:

- **Simple Nix Update GUI** enable switch, off by default.
- Flake URI override, empty to use the setup value.
- Clone path override, empty to use `ojuny.repoPath`.
- Check interval: choices are `30m`, `1h`, `6h`, `12h`, and `1d`, default `1h`.
- Notifications when updates are available, enabled by default.
- `nix-output-monitor` build graphing, enabled by default.
- Tray icon autostart, enabled by default.

A rebuild from the checker clones or pulls the flake as the invoking user, then rebuilds from the local path. The build action runs unprivileged; boot and switch actions ask for a password inside the integrated terminal. With `nix-output-monitor` enabled, privileged runs authenticate first so the prompt is not swallowed by the TUI. A **Clean Nix store?** action asks for confirmation, then runs `nix-collect-garbage --delete-older-than 30d`, a second collection, and a switch rebuild; generations older than 30 days are deleted.

The template also ships a separate DMS updater policy on the same page. It defaults to no check, no notification, and no update; its keys are advanced and use runtime apply commands. Enabling one is a local choice and does not turn on Ojuny automatic updates.

`nix-monitor` is separate from the checker. Its GC button opens `nix-cleaner`; its Rebuild button opens `nix-settings-gui`. It reports the launcher as complete when that window closes, not when the build finishes, and Cancel closes the launcher.

## Roll back

Every activation creates a generation. If an update breaks the desktop, reboot, open the boot menu, and select the previous generation.

From a running system:

```sh
sudo ojuny rebuild rollback
sudo ojuny flake rollback
sudo ojuny flake rollback 5
sudo ojuny flake generations
```

`rollback` without a generation prompts for the previous generation, the booted generation, or a number of generations back. Passing a generation number skips the prompt and activates that generation from the system profile. `sudo ojuny rebuild rollback [generation]` uses the same rollback path. Listing generations uses `ojuny flake generations`.

Rollback restores system state. It does not restore user files, Flatpak applications, or an imperative password change. A mutable account survives a rollback because it is not part of the generation.

Generations disappear when they are garbage collected or pruned. Keep at least one known good generation if you plan to test a large update. The systemd-boot generation limit is 50 by default in the template.

## Garbage collection and the store

The template enables automatic maintenance on the Nix settings page:

- `nix.gc.automatic` is on, with `nix.gc.dates = [ "weekly" ]` and `nix.gc.options = "--delete-older-than 30d"`.
- `nix.optimise.automatic` and `nix.settings.auto-optimise-store` are on.

The CLI manual path is:

```sh
sudo ojuny flake gc --dry-run
sudo ojuny flake gc
```

`ojuny flake gc` requires root for the system profile and runs Nix garbage collection with the selected flags.

`nix-cleaner` is the graphical path. It scans the store and shows GC roots, store paths, and a dependency tree. Selecting roots and pressing **clean selected** verifies the plan through a privileged helper against a fresh scan. Cleaning unlinks selected root links and runs collection through the `dev.den.nix-cleaner.clean` polkit action with `pkexec`, never `sudo`. It refuses to clean the booted or current system or Home Manager generation or the newest three system and Home Manager generations.

The package can be started from the application menu or a terminal. To explore a checkout without registering the polkit action, run it temporarily:

```sh
nix run github:ojuny-project/nix-cleaner
```

Without the polkit action, the application is effectively read-only unless run as root.

## LAN cache

The Nix settings page controls `nix-cache-discovery`, off by default. When enabled, every host runs the same daemon, serves its own store, discovers peers on the configured prefixes, and proxies paths it does not have locally.

Template defaults on the page:

| Setting | Default |
| --- | --- |
| LAN cache | off |
| Use only the LAN cache (`exclusive`) | off |
| Receive only (`receive-only`) | off |
| Detect LAN automatically | on |
| Port | `5055` |
| Scan interval | `600` seconds |
| Fixed ranges (when auto is off) | `192.168.0.0/16` |
| Fallback substituters | `https://cache.nixos.org`, `https://nix-cache.duxlabs.dev` |
| Verify fallback signatures | on |

The port must match on every device that shares a cache. With auto detection on, the daemon uses the connected subnet at startup; fixed ranges are ignored, and the service must be restarted after joining a different network. When **Use only the LAN cache** is on, the local daemon becomes the only substituter, the substituter list is hidden, and the daemon fetches missing paths from its fallback substituters itself.

The `ncd` CLI reads the local daemon: `ncd status`, `ncd peers`, `ncd details [peer]`, `ncd pause [minutes]`, and `ncd unpause`. The status endpoint only answers loopback requests. Peers advertise `ready`, `busy`, or `no-cache`; `receive-only` advertises `no-cache` while still using peers and fallback caches, and `ncd pause` advertises `no-cache` until the timer expires or `ncd unpause` runs. Runtime pause state clears on reboot.

## Limits

- The template has no Ojuny-operated cache guarantee; software not available from the configured substituters is built locally. Build time is not measured by this manual.
- The update checker reports only that the installed system differs from the configured remote; it does not list package versions.
- Rollback does not cover user data, Flatpak state, or mutable account state. Garbage collection removes older generations permanently.
- `nix-cleaner` sizes are `narSize` values from the Nix database, not disk blocks. A small drift against `nix-store --gc --print-dead` is expected because temporary roots and paths held open by processes are outside the scan. Derivation paths appear like other store paths, and `df` is comparable only when the store has its own filesystem. It has no non-NixOS module, does not edit configuration, and does not schedule cleaning.
- The LAN cache has no user authentication: any host inside the allowed clients can read every path the daemon can see. Discovery ranges are capped at 65536 addresses. TLS is not included, peer probes accept self-signed certificates, and the default public IP lookup uses a third-party service. Running non-exclusive with signature checking disabled can expose ordinary substituter access; enable signature checks outside temporary troubleshooting. Windows and macOS are not supported.
- No flake update, rollback, checker run, or garbage collection is recorded as tested for this manual page.

## Sources

- [Template updates module](https://github.com/ojuny-project/ojuny-template/blob/main/modules/02-core/10-updates.nix)
- [Template lifecycle operations](https://github.com/ojuny-project/ojuny-template/blob/main/docs/07-lifecycle.md)
- [Input update workflow](https://github.com/ojuny-project/ojuny-template/blob/main/.github/workflows/update-flake-inputs.yml)
- [ojuny CLI user guide](https://github.com/ojuny-project/ojuny-cli/blob/main/docs/user.md)
- [ojuny CLI reference](https://github.com/ojuny-project/ojuny-cli/blob/main/docs/cli-reference.md)
- [ojuny man page](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-cli/man/ojuny.1.scd)
- [simple-nix-update-gui README](https://github.com/ojuny-project/simple-nix-update-gui#readme)
- [simple-nix-update-gui module](https://github.com/ojuny-project/simple-nix-update-gui/blob/main/modules/nixos.nix)
- [nix-cleaner README](https://github.com/ojuny-project/nix-cleaner#readme)
- [nix-cache-discovery README](https://github.com/ojuny-project/nix-cache-discovery#readme)
- [nix-cache-discovery options](https://github.com/ojuny-project/nix-cache-discovery/blob/main/OPTIONS.md)
