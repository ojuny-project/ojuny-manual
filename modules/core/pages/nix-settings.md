# Nix settings

> Status: implemented in the template source and covered by resource-limit checks. No live run records a full change of every Nix setting.

## What this covers

The Nix daemon and client settings shared across Ojuny installs: packages and trusted users, flakes, substituters, the LAN cache, remote builders, device management, build job and daemon cgroup limits, garbage collection, store optimisation, and the `nix-settings-gui` integration defaults. It does not cover package updates or rollback commands, which belong to the Updates page.

## Where the settings live

The settings menu page is `modules/02-core/11-nixsettings.nix` (`Nix settings`, category `02-Core`, order 110). It declares `flake.modules.nixos.system-nixsettings` and imports the backend module `modules/backend/02-core/14-nixsettings-resources.nix` together with the modules for `nix-shell-gui`, `nix-regedit`, `nix-cache-discovery`, `nix-builder-discovery`, `nix-cleaner`, and `nix-connect`. The backend declares `ojuny.nix.maxJobs` and `ojuny.nix.cores` and computes the derived limits.

## Packages, access, and flakes

- **Unfree packages.** `nixpkgs.config.allowUnfree = true` and `nixpkgs.config.nvidia.acceptLicense = true` are on, as required by Steam, NVIDIA drivers, and other proprietary software.
- **Trusted users.** `nix.settings.trusted-users = [ "@wheel" ]` lets wheel users use the daemon and add substituters.
- **Experimental features.** `nix.settings.experimental-features = [ "nix-command" "flakes" ]` because the template is a flake.
- **Sandbox and import from derivation.** `nix.settings.sandbox = true` and `nix.settings.allow-import-from-derivation = true`.
- **Download timeouts.** `connect-timeout = 30` seconds, `stalled-download-timeout = 1200` seconds, and `download-attempts = 30`.
- **Advanced additions.** `nix.extraOptions` is a multiline field appended to `/etc/nix/nix.conf`.

The menu comment notes that GUI Nix calls and the printed rebuild command pass `--extra-experimental-features "nix-command flakes"` until the applied configuration enables the features, and that the GUIs never write `nix.conf`.

## Substituters

The shipped substituters are `https://cache.nixos.org/` and `https://nix-cache.duxlabs.dev`, with the same list under trusted substituters. Trusted public keys are `cache.nixos.org-1` and `dux-1` with the full key material. The **Substituters** list is hidden while **Use only the LAN cache** is on, because the local LAN cache daemon replaces the substituter list and fetches missing paths from upstream itself.

When the LAN cache runs in exclusive mode, `services.nix-cache-discovery.fallbackSubstituters` lists the upstream caches it consults after the local store and LAN peers: `https://cache.nixos.org` and `https://nix-cache.duxlabs.dev`. **Verify fallback signatures** (`verifyFallbackSignatures`, default `true`) verifies narinfo signatures from those fallbacks before proxying them.

## LAN cache

The LAN cache shares built store paths with other devices on the LAN and uses their caches. It is off by default.

| Setting | Default | Meaning |
| --- | --- | --- |
| `services.nix-cache-discovery.enable` | `false` | Turn the LAN cache on. |
| `services.nix-cache-discovery.exclusive` | `false` | Make the LAN cache the only substituter; hides the normal substituter list. |
| `services.nix-cache-discovery.receive-only` | `false` | Advertise no cache to peers while still using LAN peers and fallback substituters. |
| `services.nix-cache-discovery.discovery.auto` | `true` | Detect the connected subnet; fixed ranges are ignored while on. |
| `services.nix-cache-discovery.port` | `5055` | Port that must match on every participating device. |
| `services.nix-cache-discovery.discovery.interval` | `600` seconds | Scan interval, adjustable from 10 to 3600 seconds. |
| `services.nix-cache-discovery.discovery.ranges` | `[ "192.168.0.0/16" ]` | Fixed ranges when automatic detection is off. |

## Remote builders and device management

**LAN remote builders** (`services.nix-builder-discovery`) are off by default. When enabled, **Act as a builder for others** and **Use other devices as builders** both default to `ask`, with `allow` and `deny` as alternatives. The service detects the LAN subnet automatically by default and accepts fixed ranges when automatic detection is off. Advanced controls set whether to wait for a busy builder (`waitForBuilders`, default `false`), the concurrent remote job count (`maxConnections`, default 1, range 1 to 16), and an optional builder cache URL (`cacheURL`, empty for direct transfer). The first build opens an approval on both machines.

**Device management** (`services.nix-connect`) is also off by default. Its registration repository is `path:${environment.variables.OJUNY_REPO_PATH}` and its host is `networking.hostName`. When enabled, the GUI is on, the information port is 5060, the control port is 5061, the LAN firewall is opened, automatic subnet detection is on, the discovery interval is 600 seconds, and fixed discovery ranges default to `192.168.0.0/16`. Enabling `nix-connect` requires `ojuny.primaryUser` to name the primary account; the configuration backend asserts this.

## Build jobs and daemon limits

The **Build** group controls parallel builds:

- `ojuny.nix.maxJobs` is `"auto"` by default, or an explicit positive integer from the dropdown (`1`, `2`, `4`, `8`, `16`, `32`).
- `ojuny.nix.cores` defaults to `0`, which derives a value from usable hardware threads; an explicit value from 1 to 128 overrides it.
- Explicit page values override the derived values. The backend enforces that `maxJobs` is either `"auto"` or a positive integer string.

The backend reads `modules/facter.json` through `self.lib.build-resources`. If the report is missing or malformed, it falls back to 4 logical threads and 8192 MiB of memory. With a valid report it computes:

1. Logical threads from the CPU `siblings` count (or `cores` or a fallback), and physical memory from the `phys_mem` ranges.
2. CPU headroom: reserve one quarter of the threads, at least 1, and call the rest `usableThreads`.
3. Memory headroom: reserve the smaller of half the memory and the larger of 8 GiB and one quarter of the memory. The rest is build memory, at least 1024 MiB.
4. Up to 8 parallel jobs, bounded by `usableThreads` and by build memory divided by 4096 MiB, with a minimum of 1 job.
5. Cores per job as `usableThreads` divided by the job count, at least 1.
6. A cgroup budget for `nix-daemon.service`: `MemoryHigh` at 80 percent of build memory, `MemoryMax` at build memory, `MemorySwapMax = 0`, `CPUQuota` at `usableThreads * 100` percent, `OOMPolicy = continue`, and `OOMScoreAdjust = 500`.

These systemd limits contain a build that exceeds its budget in the nix-daemon build cgroup.

## Store optimisation and garbage collection

- `nix.settings.auto-optimise-store = true` hard-links identical store paths.
- `nix.optimise.automatic = true` runs periodic store optimisation.
- `nix.gc.automatic = true` enables automatic garbage collection.
- `nix.gc.dates = [ "weekly" ]` and `nix.gc.options = "--delete-older-than 30d"` define the schedule and retention.

Garbage collection and optimisation change the store without changing the running system generation.

## Nix tools

The page enables and installs the Nix tooling:

- `services.nix-shell-gui.enable = true` installs `nix-shell-gui` for temporary `nix shell` and `nix run` environments.
- `services.nix-regedit.enable = true` installs the registry editor for flakes.
- `programs.nix-cleaner.enable = true` installs `nix-cleaner`.
- `nix-output-monitor` is added to `environment.systemPackages`, so `ojuny shell` and `ojuny build` can display build graphs.

The package sources for these tools are chosen by the Binaries group on [System configuration](configuration.md).

## nix-settings-gui integration

`nix-settings-gui` is enabled on the Updates page (`services.nix-settings-gui.enable = true`). Its integration defaults are declared in `modules/02-core/10-updates.nix` and are advanced options under `services.nix-settings-gui.integration.*`:

| Option | Default | Purpose |
| --- | --- | --- |
| `showSplashOnReload` | `true` | Start the login splash around the rebuild reload. |
| `splashStartCmd` | `ojuny-login-splash-start` | Command that starts the splash before the reload. |
| `splashEndCmd` | `ojuny-login-splash-stop` | Command that stops the splash after the reload. |
| `rebuildCommand` | `sudo ojuny rebuild` | Command the GUI runs in the rebuild terminal. |
| `reloadCommand` | `dms kill && mmsg dispatch spawn_shell,dms run` | Command the rebuild wrapper runs after a successful build. |
| `terminalCommand` | `ghostty -e zsh -c` | Terminal used for the rebuild window. |

The generated defaults are written to `/etc/nix-settings-gui/integration.json`. User overrides live in `~/.config/nix-settings-gui/config.json`; the app writes that user file only when its Configure panel is saved, and user values override the shipped defaults.

`simple-nix-update-gui` is kept off in the shipped configuration (`services.simple-nix-update-gui.enable = false`), so its daemon and tray do not run. The DMS updater policy is also off, with checks disabled and a 1-day minimum notification interval if ever enabled. `nix-monitor` is separate: its GC button opens `nix-cleaner`, its Rebuild button opens `nix-settings-gui`, and it reports the launch as complete when that launcher closes, not when the build finishes. Cleaning runs through the `dev.den.nix-cleaner.clean` polkit action and `pkexec`, never `sudo`.

## Limits

- The LAN cache, remote builders, and device management are all disabled by default. LAN cache settings only appear when the cache is enabled, and fixed ranges are ignored while automatic subnet detection is on.
- Exclusive LAN cache mode hides the substitute list and relies on the cache daemon's fallback substituters; matching port numbers across peers is required.
- Derived build limits depend on a valid `facter.json`. A missing or malformed report falls back to 4 threads and 8 GiB, which is conservative for unknown hardware. The cgroup limits apply to the `nix-daemon` service.
- `nix-settings-gui` integration values are defaults for `/etc/nix-settings-gui/integration.json`. A saved user config can override them, and the app does not write that file until its Configure panel is saved.
- The disabled `simple-nix-update-gui` and DMS updater do not check for or apply updates. Ojuny does not update itself; changing flake inputs or the template still requires a deliberate build and `sudo ojuny rebuild`.

## Sources

- `modules/02-core/11-nixsettings.nix` in `ojuny-template`
- `modules/backend/02-core/14-nixsettings-resources.nix` in `ojuny-template`
- `modules/backend/01-system/10-hardware-profile.nix` in `ojuny-template` (`build-resources`)
- `modules/02-core/10-updates.nix` in `ojuny-template`
- `docs/02-settings-menu.md` in `ojuny-template`
