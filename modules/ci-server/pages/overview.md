# CI server template

> Status: implemented in the repository. Several runtime-dependent paths are listed as unverified in the repository pre-deployment checklist.

## What this covers

`ojuny-ci-server` is a self-hostable, headless CI server for Ojuny. It runs
Hydra, `nix-cache-discovery`, `nix-web-gui` and `nix-connect` on one NixOS
host. It follows the Ojuny template shape so the installer and deployment
surfaces work with it. This page covers the feature set, deploy methods,
quickstart, requirements, first boot and limits.

## Features

- Hydra with a declarative jobset generated from the flake settings.
- A local Hydra builder with dynamic PSI scheduling.
- `nix-web-gui` for browser-based flake settings, including Jobs, Builder,
  System, Web settings and Remote management pages.
- `nix-connect` for LAN discovery, pairing, install and update.
- `prepare-repo` and `regenerate-hardware` deployment applets for installers.
- The `ojuny` CLI for `ojuny rebuild` and system checks.
- `nix-cache-discovery` for the server store and LAN peers.
- PostgreSQL for Hydra.
- Optional extra filesystems for artifacts, release staging and archival.
- Local setup, installer ISO and Proxmox paths.
- A local aarch64 Hydra builder VM for aarch64 job sets, disabled by default.
- Queue maintenance and targeted Nix store repair helpers.

## Deploy methods

- Run `nix run .#setup` on an existing target. It clones a fork, generates the
  hardware, user and host modules and offers a rebuild.
- Use `nix-connect` to discover the target, pair it, install the fork and update
  it over the LAN.
- Use `nix run .#prepare-repo -- ...` and
  `nix run .#regenerate-hardware -- ...` as installer-facing applets.
- Install through an ojuny-installer ISO. The installer finds the
  configuration through `flake.modules.nixos.system-configuration`, `users`,
  `host-imports`, `system-hardware` and `system-bootloader`.
- Build a Proxmox image with:

  ```console
  nix run .#proxmox-image -- --output result
  ```

- Run the template check with `nix run .#check`.

The older custom `provision`, `install`, `remote-setup`, `remote-install` and
`prepare-remote-repository` scripts were removed. Remote setup is handled by
`nix-connect`.

## Quickstart

1. Install or open `nix-settings-gui`, or plan to use `nix-web-gui` on the
   server after setup.
2. Set `ci.git.username` to your Git user or organization.
3. Set `ci.hydra.adminPasswordHash` to an Argon2id hash. The default is locked.
4. Optionally add rows to `ci.jobs.extraRepositories` for forks and test
   branches, or edit them later on the Jobs page.
5. Save the flake.
6. Run `nix run .#setup` on the target. It writes the account page, the
   hardware module, host wiring and the `nix-connect` registration, then
   offers a rebuild.
7. Apply changes with `sudo ojuny rebuild` or `sudo ojuny rebuild boot` as
   appropriate.

After reboot, open `http://<host>:8787`. The web GUI edits custom repositories,
Hydra, the builder, the cache, storage, network and `nix-connect`. It is
reachable on `ci.network.interface` and should stay on a trusted LAN. Root
login stays disabled. The main account is the one written by setup or the
installer.

## Requirements

- Nix with flakes enabled.
- A trusted LAN. Hydra and the web GUI are limited to `ci.network.interface`;
  the cache and `nix-connect` are limited to the ranges and interface they
  open.
- PSI support (`/proc/pressure`) for the dynamic builder scheduler. Without PSI
  the builder falls back to a fixed load threshold.
- KVM on the server for VM tests and the acceptance target.
- Enough disk for ISO jobs when enabled. Minimum guidance is 4 CPU cores,
  16 GiB RAM and 256 GiB local SSD; recommended is 8 or more cores, 32 GiB or
  more RAM and 1 TiB NVMe.
- A completed account page: a real SSH key or password hash. The template's
  locked account stub is accepted by NixOS but cannot be used to log in.

## CI repositories and jobset

The standard jobset list lives in `lib/jobsets.nix` and includes the Ojuny
product repositories and `ojuny-ci-server`. Each jobset points at a flake and
uses its `hydraJobs` output. Set `ci.git.username` to test forks of the
standard repositories under your account, or add a row to
`ci.jobs.extraRepositories` for any other repository and revision.

The server builds target directories under `ci/<target>` by default
(`ci.jobs.useCiTargets = true`). The `build`, `checks`, `vmTests` and
`installReport` targets are enabled by default; ISO, persistent image,
reproducibility and acceptance are off. `ojuny-pentest-server` is disabled by
default because `main` has no flake at the evaluated revision.

Hydra runs on port 3000 with a declarative jobset applied by the
`ojuny-ci-jobsets` service and refreshed daily by a timer. The local builder
uses dynamic PSI admission and reports supported systems and features to the
queue runner. Remote builder hosts are not configured on the server; a builder
host runs `services.hydra-builder` against the queue runner gRPC endpoint.

The cache is `nix-cache-discovery` on port 5055 (LAN-only by default), and
PostgreSQL backs Hydra. See [CI server settings](settings.md) for option values
and [CI server operations](operations.md) for upgrades, coverage, backup, store
repair, queue maintenance and troubleshooting.

## Pre-deployment checklist

Before the first deployment:

1. Run `nix flake lock` and commit the lock.
2. Set the required settings: `ci.git.username`, the account page credentials,
   `ci.hydra.adminPasswordHash`, `ci.network.interface`, `ci.hostName`, and
   `ci.nixConnect.registration.repository` if the server should register a
   public fork.
3. Optionally set repository overrides, extra repositories, disabled
   repositories, storage mounts, web GUI settings, builder settings and
   `nix-connect` settings.
4. Evaluate with `nix run .#check` and `nix flake check`.
5. Check the generated jobset contract:

   ```console
   nix build .#packages.x86_64-linux.jobsets-json
   python3 scripts/check-hydra-jobs.py result
   ```

   This evaluates every repository's `hydraJobs` and needs network access. It
   is not part of the sandboxed flake check.
6. Build the server toplevel with
   `nix build .#nixosConfigurations.ci.config.system.build.toplevel`.
7. Install the target through `nix-connect` or the setup app and confirm the
   hardware and disk layout first.

## Known unverified paths

The repository pre-deployment document marks these as implemented but not
runtime-tested:

- `hydra-create-user`, `psql` and `hydra-prepare-declarative-jobset` in
  `ojuny-ci-jobsets.service`.
- Target grouping and `hydraJobs` evaluation.
- Dynamic PSI scheduling of the local `hydra-builder`.
- The `nix-connect` live install and update flow.
- `nix-web-gui` PAM login and settings saves on the server.
- Installer ISO install and the derived `ci.adminUser`.
- The Proxmox image.
- The aarch64 configuration.
- Cache discovery from a second host.
- Network filesystem mounts.

## Limits

- Hydra and the web GUI are LAN services over plain HTTP by default. Public
  HTTPS exposure needs a reverse proxy, TLS and `ci.webGui.secureCookie`, and
  is out of scope for this repository.
- Do not expose the cache or `nix-connect` ports to the internet.
- No auto-update; updates run through `nix-connect` or a rebuild.
- Remote Hydra builders are not configured over SSH and are not managed on the
  server.
- The aarch64 builder is a TCG guest, not a native aarch64 host, and startup
  requires a bootstrap generation before enabling aarch64 jobs.
- No backup automation; the flake, Hydra database and artifacts path are backed
  up manually. The Nix store is reproducible from the flake.
- No high-availability clustering or multi-server distribution.
- Storage rejects network filesystems on `/nix`, `/var/lib/postgresql` and
  `/var/lib/hydra`.
- The repository has not recorded a full hardware/KVM end-to-end campaign for
  the unverified paths above.

## Sources

- [ojuny-ci-server README](https://github.com/ojuny-project/ojuny-ci-server/blob/main/README.md)
- [Pre-deployment checklist](https://github.com/ojuny-project/ojuny-ci-server/blob/main/docs/pre-deployment.md)
- [Setup](https://github.com/ojuny-project/ojuny-ci-server/blob/main/docs/setup.md)
- [Jobs](https://github.com/ojuny-project/ojuny-ci-server/blob/main/docs/jobs.md)
- [Sizing](https://github.com/ojuny-project/ojuny-ci-server/blob/main/docs/sizing.md)
- [Heavy testing](https://github.com/ojuny-project/ojuny-ci-server/blob/main/docs/heavy-testing.md)
