# CI server template

> Status: implemented in the repository. Several runtime-dependent paths are listed as unverified in the repository pre-deployment checklist.

## What this covers

`ojuny-ci-server` is a self-hostable, headless CI server for Ojuny. It runs
Hydra, `nix-cache-discovery`, `nix-web-gui` and `nix-connect` on one NixOS
host. It follows the Ojuny template shape so the installer and deployment
surfaces work with it. This page covers the feature set, deploy methods,
quickstart, requirements, first boot, pre-deployment checks and limits.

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

- Run `nix run .#setup` on an existing target; generic setup details and
  generated files are on `Setup script install` in `install`.
- Use `nix-connect` to discover the target, pair it, install the fork and update
  it over the LAN; behavior is on `nix-connect` in `nix-connect`.
- Use `nix run .#prepare-repo -- ...` and
  `nix run .#regenerate-hardware -- ...` as installer-facing applets; their
  contract is on `Flake module contract` in `core`.
- Install through an ojuny-installer ISO. Generated module discovery follows
  `Flake module contract` in `core`.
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
6. Run `nix run .#setup` on the target as described in `Setup script install`
   in `install`.
7. Apply changes with `sudo ojuny rebuild`; rebuild modes are on `Build and
   rebuild` in `cli`.

After reboot, open `http://<host>:8787`. CI-specific pages, option defaults and
validation are on [CI server settings](settings.md).

## Requirements

- Generic setup prerequisites are on `Setup script install` in `install`.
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

The standard jobset list lives in `lib/jobsets.nix`; each jobset points at a
flake and uses its `hydraJobs` output. Set `ci.git.username` to test forks of
the standard repositories, or add rows to `ci.jobs.extraRepositories`.
Target layout, target and system switches, repository overrides, extra
repository rules and jobset names are on [CI server settings](settings.md).
Hydra, the local builder, the cache and PostgreSQL wiring are described there;
`CI server operations` in `ci-server` covers upgrades, backup, store repair,
queue maintenance and troubleshooting.

## Pre-deployment checklist

Before the first deployment:

1. Run `nix flake lock` and commit the lock.
2. Complete the settings in Quickstart, adding `ci.network.interface`,
   `ci.hostName` and optional registration; optional settings are on
   `CI server settings` in `ci-server`.
3. Evaluate with `nix run .#check` and `nix flake check`.
4. Check the generated jobset contract:

   ```console
   nix build .#packages.x86_64-linux.jobsets-json
   python3 scripts/check-hydra-jobs.py result
   ```

   This evaluates every repository's `hydraJobs` and needs network access. It
   is not part of the sandboxed flake check.
5. Build the server toplevel with
   `nix build .#nixosConfigurations.ci.config.system.build.toplevel`.
6. Install the target through `nix-connect` or the setup app and confirm the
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

- Hydra and the web GUI are LAN services over plain HTTP by default; public
  HTTPS exposure is out of scope for this repository.
- No auto-update; updates run through `nix-connect` or a rebuild.
- No high-availability clustering or multi-server distribution.
- The repository has not recorded a full hardware/KVM end-to-end campaign for
  the unverified paths above.

Tool limits are on `nix-web-gui` in `nix-web-gui`, `nix-cache-discovery` in
`nix-cache-discovery` and `nix-connect` in `nix-connect`. Storage, backup,
aarch64 and store-maintenance limits are on `CI server settings` and `CI server
operations` in `ci-server`.

## Sources

- [ojuny-ci-server README](https://github.com/ojuny-project/ojuny-ci-server/blob/main/README.md)
- [Pre-deployment checklist](https://github.com/ojuny-project/ojuny-ci-server/blob/main/docs/pre-deployment.md)
- [Setup](https://github.com/ojuny-project/ojuny-ci-server/blob/main/docs/setup.md)
- [Jobs](https://github.com/ojuny-project/ojuny-ci-server/blob/main/docs/jobs.md)
- [Sizing](https://github.com/ojuny-project/ojuny-ci-server/blob/main/docs/sizing.md)
- [Heavy testing](https://github.com/ojuny-project/ojuny-ci-server/blob/main/docs/heavy-testing.md)
