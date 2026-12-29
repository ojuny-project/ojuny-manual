# CI server operations

> Status: implemented in the repository. Several runtime paths are listed as unverified in the pre-deployment checklist; no hardware/KVM end-to-end campaign is recorded.

## What this covers

Day-to-day operation of `ojuny-ci-server`: first boot checks, upgrades,
rollback, backups and restore, garbage collection, store health, Hydra queue
maintenance, the aarch64 builder VM, logs, health checks and troubleshooting.

## First boot and health checks

After install, check the main services:

```console
systemctl status hydra-server hydra-queue-runner hydra-builder
systemctl status nix-cache-discovery ojuny-ci-jobsets nix-web-gui nix-connect
curl http://127.0.0.1:3000
curl http://127.0.0.1:5055/nix-cache-info
curl http://<host>:8787
```

The `ojuny` project and its declarative jobset should exist in Hydra. If the
jobset is missing, run `sudo systemctl start ojuny-ci-jobsets` and read
`journalctl -u ojuny-ci-jobsets`. Check `ojuny --version` and
`sudo ojuny --dry-run rebuild` if the CLI is available.

Additional checks listed in the repository:

- `systemctl status ci-aarch64-builder` and
  `systemctl status ojuny-aarch64-builder-health.timer` when aarch64 is on.
- `systemctl status ojuny-hydra-queue-reaper.timer`.
- `curl http://<host>:5055/nix-cache-info` from a peer.

## Upgrades

Update with `nix-connect` from a paired administration device, or update the
flake inputs and apply locally:

```console
nix flake update
sudo ojuny rebuild
```

The flake lock is the snapshot. Rebuild behavior is on `Build and rebuild` in
`cli`.

## Rollback

Generic generation rollback is on `Lifecycle operations` in `lifecycle`;
rollback commands and modes are on `Build and rebuild` in `cli`. `nix-connect`
uses deploy-rs magic rollback for remote updates; see `nix-connect` in
`nix-connect`. After any rollback, check the Hydra database and services before
starting new builds.

## Backups and restore

Back up:

- the flake repository and its lock;
- the Hydra PostgreSQL database;
- the artifacts path (`ci.storage.artifactsPath`), if it is not already on
  redundant storage.

Do not back up the Nix store; it is reproducible from the flake. Example
database backup:

```console
sudo -u postgres pg_dump hydra > hydra-$(date +%F).sql
```

Restore into an empty database before starting Hydra. A full restore:

1. Reinstall the same flake.
2. Restore the Hydra database.
3. Restore the artifacts path.
4. Rebuild and reboot with `sudo ojuny rebuild`.

The jobset is regenerated from the flake on boot by `ojuny-ci-jobsets`. Client
machines using the cache should be pointed at the new server or the same
hostname after restore.

## Garbage collection and store health

Garbage collection and automatic store optimisation are configured on the
System page described on `CI server settings` in `ci-server`.

Store repair is targeted:

- `nix-store-heal.service` scans the `hydra-evaluator` and
  `hydra-queue-runner` journals and recent Hydra `EvaluationErrors` rows for
  `file is empty`, `is corrupted` and `unexpected end of file`, and scans the
  store for zero-length top-level files. It runs every ten minutes, when
  either Hydra unit fails, and can be run by hand with
  `sudo ojuny-store-heal -24h`.
- A path that no substituter has is repaired if possible. When the path is a
  derivation, its referrer `.drv` files are deleted with it in one
  `nix-store --delete --ignore-liveness` call after matching Hydra GC roots are
  removed. The next Hydra evaluation recreates and rebuilds it. A corrupt
  output that is not a derivation is reported.
- If a path is still alive, the service logs its roots and referrers and exits
  with status 2 so the journal shows the cause instead of repeating the retry.
- `nix-store-verify.service` runs `nix-store --verify` daily. It checks
  registration and path presence only; it does not hash contents or take the
  store lock for a long scan. Inspect the timers with:

  ```console
  systemctl status nix-store-heal.timer nix-store-verify.timer
  journalctl -u nix-store-heal -u nix-store-verify
  ```

- A full content check is manual and blocks the store:

  ```console
  sudo ojuny-store-verify
  ```

  Run it during maintenance, not during activation.

## Hydra queue maintenance

`ojuny-hydra-queue-reaper.timer` runs hourly. It cancels builds queued for more
than six hours in evaluations older than the latest evaluation of the same
jobset, then forces a new evaluation of the affected jobsets. It runs as the
`hydra` user against the local database, so it needs no Hydra session.

Operations:

```console
sudo -u hydra ojuny-hydra-queue-health 6
sudo -u hydra ojuny-hydra-queue-reaper 6
sudo -u hydra ojuny-hydra-force-eval checks-ojuny-template
sudo -u hydra ojuny-hydra-force-all
```

`ojuny-hydra-queue-health` reports stale queued builds without changing them
and exits non-zero when one is found. `ojuny-hydra-force-eval` forces one
jobset after a push; multiple jobset names are accepted and validated.
`ojuny-hydra-force-all` re-evaluates every `ojuny` jobset and re-queues every
current failed build for a rebuild. Forcing evaluation from the HTTP API
requires an authenticated Hydra session, for example:

```console
curl -X POST -b 'hydra_session=<session>' \
  'http://<host>:3000/api/push?jobsets=ojuny:checks-ojuny-template&force=1'
```

Inspect the timer with `systemctl status ojuny-hydra-queue-reaper.timer` and
`journalctl -u ojuny-hydra-queue-reaper`.

## aarch64 builder VM

The x86_64 host can run an aarch64 NixOS guest named `ci-aarch64-builder`,
configured as `nixosConfigurations.ci-aarch64-builder`. It runs
`services.hydra-builder` and advertises `aarch64-linux` with no features.
Because it runs under TCG it has no KVM and does not advertise `kvm`. It is not
a deploy-rs target and is excluded from `deploy.nodes`.

The unit runs `config.system.build.vm`; the disk image is
`/var/lib/ci-aarch64-builder/nixos.qcow2` and is recreated on first start. The
guest uses QEMU user-mode networking (SLiRP) with static networking:

- `eth0` is `10.0.2.15/24`, gateway `10.0.2.2`, nameserver `10.0.2.3`;
- SLiRP maps host alias `10.0.2.2` to host loopback;
- the queue runner gRPC listener is `127.0.0.1:50051`;
- the guest connects to `http://10.0.2.2:50051`; the local x86_64 builder
  connects to `http://127.0.0.1:50051`;
- the gRPC port is not opened on the LAN and the firewall is unchanged.

Resource caps are 4 vCPU, 8192 MiB RAM, 50 GiB disk, builder `maxJobs = 2`,
`buildCores = 0`; the host unit caps CPU at 400 percent, memory at 9216M and
sets `Nice = 10`. The guest overlays the host store with a writable upper layer
on the disk image and runs daily Nix GC removing paths older than seven days.
It services the QEMU `i6300esb` watchdog with `RuntimeWatchdogSec = 1min` and
reboots on panic. `ojuny-aarch64-builder-health.timer` checks Hydra's
`/machines` JSON after a five minute startup grace and restarts the VM when
the builder is missing, its ping is older than two minutes, or it reports more
running jobs than its max for ten minutes.

Inspect and control it:

```console
systemctl status ci-aarch64-builder
journalctl -u ci-aarch64-builder
systemctl restart ci-aarch64-builder
pgrep -af qemu-system-aarch64
```

Bootstrap warning: `boot.binfmt.emulatedSystems = [ "aarch64-linux" ]` is
always configured so the first generation only registers emulation. Leave
`ci.jobs.systems.aarch64.enable = false` for that first generation, then enable
it for the next generation so the aarch64 VM closure can be built under QEMU
user emulation. If aarch64 jobs stay queued, check `hydra-queue-runner`,
`ss -ltn '( sport = :50051 )'`, and the guest journal for `10.0.2.2:50051`.

If the queue runner gRPC socket changes address during activation, systemd may
mark `hydra-queue-runner-grpc.socket` not functional and the queue runner can
fail with `No listenfd TCP or Unix listener at index 1 for gRPC`. Recover with:

```console
sudo systemctl restart hydra-queue-runner-grpc.socket hydra-queue-runner-rest.socket
sudo systemctl restart hydra-queue-runner.service hydra-builder.service
```

To recreate the guest disk after a failed upgrade, stop the unit, remove
`/var/lib/ci-aarch64-builder/nixos.qcow2`, and start it again.

## Logs

```console
journalctl -u hydra-server -u hydra-queue-runner -u hydra-builder -u ojuny-ci-jobsets
journalctl -u nix-cache-discovery
journalctl -u ojuny-hydra-queue-reaper
journalctl -u nix-web-gui
journalctl -u nix-connect
```

## Troubleshooting

### Hydra does not start

Check `systemctl status hydra-server` and
`journalctl -u hydra-server -u postgresql`; confirm PostgreSQL is running and
the Hydra database exists. On a reserved-superuser connection error, inspect
`pg_stat_activity` and restart PostgreSQL and Hydra if connections leaked;
connection and worker limits are on the Hydra page of `CI server settings` in
`ci-server`.

### Builds stay queued

Check `systemctl status hydra-builder` and
`journalctl -u hydra-builder -u hydra-queue-runner`. Hydra builds only through
a builder agent; the server runs one local builder. Builder limits are on the
Builder page of `CI server settings` in `ci-server`. Check the queue with
`ojuny-hydra-queue-health 6` and the reaper timer.

### The jobset does not appear or is stale

Check `systemctl status ojuny-ci-jobsets` and its journal. The service creates
the admin user, the `ojuny` project and the declarative jobset. A failing
`hydra-create-user` is a warning; a failing `psql` or
`hydra-prepare-declarative-jobset` is an error. Trigger it manually with
`sudo systemctl start ojuny-ci-jobsets`.

### Cache is not discovered

Check `systemctl status nix-cache-discovery` and
`curl http://<host>:5055/nix-cache-info` from a peer. Configuration is on
`CI server settings` in `ci-server`; discovery behavior and limits are on
`nix-cache-discovery` in `nix-cache-discovery`.

### A mount fails

Validation and examples are on the Storage page of `CI server settings` in
`ci-server`; generic mount failure checks are on `Storage and mounts` in
`storage`.

### Settings do not appear in the GUI

Check annotation placement on `CI server settings` in `ci-server`; annotation
rules are on `Menu and option annotations` in `settings-menu`.

### The web GUI does not answer

Check `systemctl status nix-web-gui` and its journal. Listener, firewall and
interface settings are on `CI server settings` in `ci-server`; login and
session behavior are on `nix-web-gui` in `nix-web-gui`.

### nix-connect does not see the target

Check `systemctl status nix-connect` and its journal; confirm firewall ports,
discovery ranges, and pairing on `CI server settings` in `ci-server`.
Discovery and deploy target behavior are on `nix-connect` in `nix-connect`.

### nix-connect install fails

Confirm the target is discovered and paired, the fork URL and branch are
reachable from the target, the disk and host attribute are correct, and the
target has a wheel account or the live account has passwordless sudo. Install
and consent behavior are on `nix-connect` in `nix-connect`.

## Limits

- Backups and restore are manual; no scheduled database or artifact backup is
  included.
- Store heal is targeted to paths named in logs and recent evaluation errors;
  it is not a subscription to all store corruption.
- The full content verify command blocks the store and must be run manually.
- The queue reaper cancels builds that are no longer current and old; it does
  not fix a broken builder or database.
- The aarch64 guest runs under TCG and is much slower than native hardware.
- No automatic port forwarding.

Template and settings limits are on `CI server template` and `CI server
settings` in `ci-server`.

## Sources

- [Operations](https://github.com/ojuny-project/ojuny-ci-server/blob/main/docs/operations.md)
- [Troubleshooting](https://github.com/ojuny-project/ojuny-ci-server/blob/main/docs/troubleshooting.md)
- [Sizing](https://github.com/ojuny-project/ojuny-ci-server/blob/main/docs/sizing.md)
- [Storage](https://github.com/ojuny-project/ojuny-ci-server/blob/main/docs/storage.md)
- [Hydra queue module](https://github.com/ojuny-project/ojuny-ci-server/blob/main/nixos/hydra-queue.nix)
- [Store heal module](https://github.com/ojuny-project/ojuny-ci-server/blob/main/nixos/store-heal.nix)
- [aarch64 host module](https://github.com/ojuny-project/ojuny-ci-server/blob/main/modules/00-host.nix)
