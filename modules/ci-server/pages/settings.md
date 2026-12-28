# CI server settings

> Status: implemented in the repository. Settings pages are comment-annotated Nix modules edited by `nix-settings-gui` or `nix-web-gui`.

## What this covers

The configuration surface of `ojuny-ci-server`: the browser settings workflow,
the CI identity and account model, and the Jobs, Builder, Cache, Storage,
Network, Web UI settings, Remote management, Hydra and System pages with their
defaults and validation rules.

## Settings workflow

The server exposes `nix-web-gui` on `ci.network.interface:8787` by default.
`nix-settings-gui` on a workstation edits the same comment-driven pages. Both
write ordinary Nix assignments. After saving a change, update the device with
`nix-connect` or rebuild locally with `sudo ojuny rebuild` (or
`sudo ojuny rebuild boot` when boot mode is wanted).

The option declarations and annotated defaults are in `nixos/` and `modules/`.
`modules/` holds the flake-parts module declarations that setup and installers
rewrite. Setup and the installer write `modules/00-user.nix` before evaluation;
`ci.adminUser` is derived from `ojuny.primaryUser` there, falling back to the
generated account. The installer also writes `networking.hostName`,
`system.stateVersion` and `ojuny.repoPath` into `modules/00-system.nix`. Setup
writes `ojuny.repoPath` to the clone directory.

An `@option` comment must sit directly above an assignment in a plain attribute
set or a `lib.mkIf` set. It cannot be inside `lib.mkMerge`, a list, `map`,
`forEach` or `lib.optionalAttrs`. The repository options-coverage check enforces
this. Keep `ci.hostName` equal to the installed hostname when Hydra URLs must
match it.

## CI identity

The CI identity page sets:

- `ci.git.username`: Git host user or organization, default `ojuny-project`.
- `ci.git.host`: Git host for repository URLs, default `github.com`.
- `ci.git.protocol`: only `https` is supported.
- `ci.git.tokenFile`: optional netrc file for private repositories, applied as
  `nix.settings.netrc-file`.
- `ci.git.repositories`: per-standard-repository name overrides keyed by the
  standard name.
- `ci.hostName` default `ci`, `ci.domain` default `lan`, `ci.timeZone` default
  `UTC`, `ci.locale` default `en_US.UTF-8`, `ci.keyMap` default `us`.
- `ci.ssh.port` default 22.
- `ci.adminUser`: derived from `ojuny.primaryUser` when set, otherwise detected
  from the generated user page. It is the system and Hydra administrator name.

The account page owns the username, UID, description, groups, password hash,
SSH keys and shell. Root SSH login is disabled. `ci.git.username` is the only
Git setting needed when you fork the Ojuny repositories under your own account
or organization with the same names.

## Jobs page

`lib/jobsets.nix` turns `ci.jobs.*` and the repository list into Hydra jobsets.
Each jobset is one target. Target switches:

| Target | Default |
| --- | --- |
| `ci.jobs.build` | on |
| `ci.jobs.checks` | on |
| `ci.jobs.vmTests` | on |
| `ci.jobs.installReport` | on |
| `ci.jobs.isos` | off |
| `ci.jobs.persistentImage` | off |
| `ci.jobs.reproducibility` | off |
| `ci.jobs.acceptance` | off |

`build` aggregates every package and system toplevel. `checks` selects unit,
compiler and light checks. `vmTests`, `isos`, `persistentImage`,
`reproducibility`, `acceptance` and `installReport` select their own jobs.
Every file under `ci/tests/` is imported by exactly one target.

System switches:

- `ci.jobs.systems.x86_64.enable` defaults true and creates x86_64 jobsets.
- `ci.jobs.systems.aarch64.enable` defaults false and creates aarch64 jobsets
  plus the aarch64 builder VM. It requires `ci.jobs.useCiTargets = true`.
- At least one system switch must stay on.

A jobspec exists only when its system switch, target switch and repository
membership all hold. Turning a system off hides its jobsets with `enabled = 0`
and `hidden = 1`; it does not delete them.

`ci.jobs.useCiTargets` defaults true. Standard x86_64 jobsets point at
`<repoUrl>?dir=ci/<target>`; standard aarch64 jobsets point at
`<repoUrl>?dir=ci/aarch64/<target>`. An extra repository points at
`<repoUrl>?dir=<repo.dir>/ci/<target>`, or `?dir=ci/<target>` when `dir` is
empty; extra repositories run on x86_64 only. Turn `useCiTargets` off only for
a repository not migrated to the `ci/` layout.

The standard repository list is in `lib/jobsets.nix`. It includes the Ojuny
product repositories and `ojuny-ci-server`. aarch64 membership is limited to
`build` and `checks` lists.

`ci.jobs.disabledRepositories` defaults to `[ "ojuny-pentest-server" ]` because
that repository has no flake on `main`. Disabled repositories stay in the
standard list so they return when a flake exists.

`ci.jobs.extraRepositories` adds rows of `name`, `url`, optional `ref`, optional
`dir`, and space-separated `groups` (default `checks`). A row must have a non-empty
name, URL and at least one target; groups must be known targets; jobset names
must be unique across all jobsets. `ref` is appended to `github:`, `gitlab:` and
`sourcehut:` refs and passed as `?ref=` for other URLs. The jobset name is
`<target>-<name>`.

The jobset names are `<target>-<repository>` for x86_64 and
`aarch64-<target>-<repository>` for aarch64. Every target flake exposes
`hydraJobs.<system>.full` for its own system only: x86_64 under `ci/<target>`
and aarch64 under `ci/aarch64/<target>`. A target name is a jobset label and
does not select a subset of jobs. Use `nix build .#packages.x86_64-linux.jobsets-json`
and `python3 scripts/check-hydra-jobs.py result` to check the generated jobsets.

## Builder page

The server runs one local `hydra-builder`. Settings:

- `ci.builder.enable` default true.
- `ci.builder.buildCores` default 0, giving each build all local cores.
- `ci.builder.maxJobs` default 0, using dynamic PSI scheduling with an
  effectively uncapped local ceiling (internal value 65535). A positive value
  sets the cap. The queue runner uses `DynamicWithMaxJobLimit`.
- `ci.builder.speedFactor` default 1.0.
- `ci.builder.cpuPsiThreshold` default 75 percent and
  `ci.builder.memPsiThreshold` default 80 percent over a 10 second window.
- `ci.builder.load1Threshold` default 8.0, the fallback when PSI is unavailable.
- `ci.builder.buildDirAvailThreshold` default 10 percent and
  `ci.builder.storeAvailThreshold` default 10 percent.
- `ci.builder.systems` and `ci.builder.supportedFeatures` default to null,
  meaning read from Nix. While aarch64 jobs are off the local builder advertises
  only `x86_64-linux`. The server pins `ci.builder.systems = [ "x86_64-linux" ]`
  for the host while the aarch64 guest handles aarch64 jobs.

Remote Hydra builders are not configured on the server. A builder host runs
`services.hydra-builder` with `queueRunnerAddr` pointing at the queue runner
gRPC endpoint; a non-local endpoint needs mTLS or an authorization file listed
in the server's `tokenPaths`. See `examples/remote-builders.nix`.

## Cache page

`ci.cache.enable` defaults true and runs `nix-cache-discovery` on port 5055.
Settings:

- `ci.cache.port` default 5055.
- `ci.cache.openFirewall` default true; opens the cache port only to private,
  link-local and unique-local ranges and never to internet addresses.
- `ci.cache.alwaysEnabled` default true so the cache stays `ready` under CPU or
  IO pressure; explicit `ncd pause` and receive-only still apply.
- `ci.cache.discovery.auto` default true; otherwise use
  `ci.cache.discovery.ranges`. Interval default 60 seconds.

The cache serves its own store and discovers peers on the same network and
port. It is an exclusive cache with priority 30 and fallback substituters
`cache.nixos.org` and `nix-cache.duxlabs.dev`, with fallback signature
verification. The network module does not open the cache port; only this page
does. There is no project signing key; trust comes from LAN membership.

## Storage page

`ci.storage.artifactsPath` defaults to `/var/lib/ojuny-ci/artifacts`. It is
owned by the `ojuny-ci` system user, created by `systemd.tmpfiles`. The server
works on a single disk; the Nix store, PostgreSQL and Hydra stay on local block
storage.

`ci.storage.mounts` is a table of `path`, `device`, `fsType`, `options` and
`enable`. Options are space-separated. It supports local data disks, GlusterFS,
NFS and SMB/cifs. Examples in the repository cover GlusterFS, NFS and a second
local disk on the artifacts path. Network filesystems need `_netdev`.
Evaluation rejects network filesystems on `/nix`, `/var/lib/postgresql` and
`/var/lib/hydra`.

## Network page

`ci.network.mode` is `dhcp` or `static` (default `dhcp`), with `interface`
(default `eth0`), and static `address`, `prefixLength`, `gateway` and `dns`
fields. The module sets `networking.useDHCP`, interface addresses, default
gateway and resolvers.

Firewall behavior:

- SSH port (`ci.ssh.port`) is opened globally.
- Hydra port (`ci.hydra.port`) is opened on `ci.network.interface` when Hydra
  is enabled.
- The web GUI port is opened on `ci.network.interface` when the web GUI is
  enabled with firewall on and a non-loopback listen address.
- `nix-connect` information and control ports are opened on the interface when
  its firewall switch is on.
- The cache port is opened only by the cache module with its private-range rule.

## Hydra page

Hydra runs by default on port 3000, bind address `0.0.0.0`, and uses PostgreSQL
with `max_connections = 200` and 10 superuser-reserved connections. Settings:

- `ci.hydra.enable` default true.
- `ci.hydra.port` default 3000 and `ci.hydra.bindAddress` default `0.0.0.0`.
- `ci.hydra.adminPasswordHash` default `!` (locked). Set an Argon2id hash.
- `ci.hydra.maxOutputSize` default 0, no per-output cap.
- `ci.hydra.minimumDiskFree` default 20 GiB and
  `minimumDiskFreeEvaluator` default 10 GiB.
- `ci.hydra.useSubstitutes` default true.
- `ci.hydra.evaluatorMemory` default 0. Zero derives worker count and per-worker
  memory from `MemTotal` at boot, keeping the combined budget within half of
  RAM; a positive MiB value sets `evaluator_max_memory_size` in the evaluator
  TOML and skips the derivation.

The Hydra web server is limited to 10 workers, with 2 minimum and 3 maximum
spare servers. The evaluator uses `max_concurrent_evals = 1` so one evaluation
can use the full derived memory budget. The queue runner uses
`DynamicWithMaxJobLimit` and fails unsupported jobs after 600 seconds. The
generated evaluator files live under `/run/ojuny-ci`.

Generate a Hydra password hash with:

```console
nix shell nixpkgs#libargon2 -c argon2 ...
```

The `ojuny-ci-jobsets.service` service runs after Hydra and PostgreSQL,
creates or updates the Hydra administrator, ensures the `ojuny` project exists
and applies the declarative jobset with `hydra-prepare-declarative-jobset`.
The same service runs daily from `ojuny-ci-jobsets.timer`.

## Web UI settings page

`ci.webGui.enable` defaults true and runs `nix-web-gui`. Defaults:

- `listenAddress` `0.0.0.0`, `port` 8787.
- `allowRemote` true, `allowedGroups` `[ "wheel" ]`, `openFirewall` true.
- `withOjunyWidgets` false, so the server does not draw desktop widgets.
- `flakePath` defaults to `ojuny.repoPath` resolved under the admin home.
- `startupPage` null.
- `sessionTtlSeconds` 43200, `maxSessions` 16, `secureCookie` false.
- `theme` `tokyo-night-storm`, used by Stylix and the web GUI.

`environment.etc."nix-settings-gui/integration.json"` sets the rebuild command
to `sudo ojuny rebuild`.

For loopback-only access set `ci.webGui.listenAddress = "127.0.0.1"`,
`ci.webGui.allowRemote = false` and `ci.webGui.openFirewall = false`, then use
an SSH tunnel (`ssh -L 8787:127.0.0.1:8787 <user>@<host>`). If the GUI must
cross an untrusted network, put TLS in front and set `secureCookie = true`.

## Remote management page

The Remote management page configures `nix-connect`:

- `ci.nixConnect.enable` default true.
- `ci.nixConnect.cli` default true, `ci.nixConnect.gui` default false.
- `infoPort` 5060, `controlPort` 5061, `openFirewall` true (opens both on
  `ci.network.interface`).
- `discovery.auto` true, `ranges` empty, `interval` 60, `timeout` 2,
  `workers` 64.
- `trustedNetworks` empty and `publicIpUrl` empty.
- `magicRollback.enable` true, `mode` `automatic`, `automaticTimeout` 60,
  `manualTimeout` 600.
- `registration.repository` empty, `branch` `main`, `host` `ci`. Setup records
  the fork URL and current branch here.

The page passes `sshUser = ci.adminUser`, `sshPort = ci.ssh.port`, members
`[ ci.adminUser ]` and `openFirewall = false` to the `services.nix-connect`
module because the network module owns the per-interface firewall openings.
The `nix-connect` daemon writes `/var/lib/nix-connect/admin_ssh.pub`; the
module authorizes it for the main account when the file exists. A repository
`nixos/connect.nix` page with `ci.connect` options also exists but is not
imported by the default module list; use the Remote management page.

## System page

- `ci.system.gc.enable` default true, `dates` default `weekly`, `options`
  default `--delete-older-than 30d`.
- `ci.system.optimise` default true (automatic Nix store optimisation).
- Root SSH login is disabled, the OpenSSH port is `ci.ssh.port`, and the QEMU
  guest agent is enabled on installed hosts and the Proxmox image.
- Nix settings include flakes, the `cache.nixos.org` and
  `nix-cache.duxlabs.dev` substituters, trusted users root and `ci.adminUser`,
  and `max-jobs = "auto"` and `cores = 0` defaults.

## Limits

- Every GUI edit is a normal flake change; review it before deployment.
- `@option` annotations do not work inside lists, `map`, `forEach`,
  `lib.mkMerge` or `lib.optionalAttrs`; restructure the module.
- The default transport is plain HTTP on a trusted LAN. Hydra and the web GUI
  are not public services.
- `ci.git.protocol` supports HTTPS only; SSH Git URLs are not implemented.
- Extra repositories run on x86_64 only.
- The aarch64 system requires `useCiTargets` and a bootstrap generation before
  the VM closure can be built under emulation.
- The cache is unsigned; do not route it over an untrusted network.
- The unimported `ci.connect` page is not part of the default configuration.

## Sources

- [Settings](https://github.com/ojuny-project/ojuny-ci-server/blob/main/docs/settings.md)
- [Jobs](https://github.com/ojuny-project/ojuny-ci-server/blob/main/docs/jobs.md)
- [Cache](https://github.com/ojuny-project/ojuny-ci-server/blob/main/docs/cache.md)
- [Storage](https://github.com/ojuny-project/ojuny-ci-server/blob/main/docs/storage.md)
- [Security](https://github.com/ojuny-project/ojuny-ci-server/blob/main/docs/security.md)
- [Settings module](https://github.com/ojuny-project/ojuny-ci-server/blob/main/nixos/settings.nix)
- [Jobs module](https://github.com/ojuny-project/ojuny-ci-server/blob/main/nixos/jobsets.nix)
- [Hydra module](https://github.com/ojuny-project/ojuny-ci-server/blob/main/nixos/hydra.nix)
