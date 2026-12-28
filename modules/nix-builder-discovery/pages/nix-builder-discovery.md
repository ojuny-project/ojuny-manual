# nix-builder-discovery

> Status: early implementation. Applies to nix-builder-discovery 0.1.0. The two-node VM test passes. The full trust and retry matrix, per-user pairing UI, input transfer without a cache, and Ojuny integration remain pending.

## What this covers

What nix-builder-discovery (NBD) is, how to enable it through the Ojuny template, how its public discovery plane, trust records, pairing flow, pinned mTLS job API, build hook, and lease broker work, which CLI commands exist, the module options and defaults, the security model, and the current limits.

## Purpose

NBD is a standalone Go service that lets Nix use other machines on a LAN as remote builders. It discovers peers, pairs devices with explicit approval on both sides, and runs each derivation as a job on an idle builder. A lost job can reattach during a reconnect grace and is retried on another builder after a transport failure.

NBD is independent of nix-cache-discovery. It has its own discovery port, trust store, and CLI, and does not read or write NCD state. The two are expected to run together so build inputs and outputs can move through the LAN cache.

NBD does not use SSH and does not give a client a Nix daemon connection. Device identity is an Ed25519 key generated at first start. The job API uses mutual TLS pinned to the approved key, and the builder runs Nix work as its unprivileged service user while the system Nix daemon supplies the sandbox.

NBD is not a binary cache and does not replace Nix's remote-build support. Instead it sets Nix's `build-hook` to a custom hook. The hook owns each derivation attempt, so it can submit a job, follow it, and retry on another builder instead of failing the derivation when a builder disappears.

## Enable through the Ojuny template

Enable `services.nix-builder-discovery` in the Ojuny template configuration and choose incoming and outgoing defaults, then rebuild:

```sh
sudo ojuny rebuild
```

Example:

```nix
services.nix-builder-discovery = {
  enable = true;
  defaults.incoming = "allow";
  defaults.outgoing = "allow";
  discovery.auto = true;
};
```

The module requires either `discovery.ranges` or `discovery.auto = true`, and requires `infoPort` and `buildPort` to differ. It creates the `nix-builder-discovery` system user and group, the state directory (mode 0700) and runtime directory (mode 0755), the control socket group membership from `controlUsers`, the systemd service, and private-address firewall rules. It sets `nix.settings.build-hook` to the package's `nix-builder-discovery hook` command. It does not enable SSH and does not add a trusted user. The service runs as the unprivileged service user with systemd hardening including `ProtectSystem = strict`, `ProtectHome`, `PrivateTmp`, address-family restrictions, and restart on failure.

The flake also exposes the package and a bundled binary release path, defaulting to building from source. For a one-shot identity or version check from a development shell, the CLI is `nix-builder-discovery`.

## Three planes

### Public info plane

The public plane is always on when the service is enabled. It is plain HTTP and carries public data. The endpoint is `GET /.nix-builder-discovery/v1/info` on `infoPort` (default 5056).

The payload is key/value text signed with the device's Ed25519 identity:

```text
id=<base32 sha256 of public key>
version=1
hostname=<hostname>
systems=x86_64-linux,...
info-port=5056
build-port=5057
cache-url=<optional binary cache URL>
state=idle|busy
busy-reason=session|local-build|remote-build|battery
accepting=0|1
slots=<connection cap>
key=<base64 ed25519 public key>
timestamp=<unix seconds>
sig=<base64 ed25519 signature over every preceding byte>
```

The signature covers the exact bytes before `sig`, so no canonicalization is needed. It proves possession of the advertised key and binds the fields to that key. It does not prove the hostname; the device fingerprint is the identity. The timestamp has a ten-minute tolerance and is a replay hint, not an authorization decision. A denied device still answers the public endpoint and is still listed; visibility does not depend on trust.

`state` is `idle` only while the idle policy holds. `busy-reason` names the first condition that made the device busy: a remote job (`remote-build`), a local Nix build (`local-build`), a non-idle local session (`session`), or battery power when a battery exists (`battery`). `accepting` is true only when the incoming default is not `deny`, the connection cap is not reached, and the idle session and power checks pass. These fields are selection hints and never authorize a job.

Discovery scans configured prefixes or the connected subnet at startup, with a probe interval, per-probe timeout, worker count, self-exclusion, and a 65536-address scan cap. The registry prunes a peer after five missed scans. Peers are addressed by fingerprint.

### Trust plane

Trust is stored per device in a local JSON store with atomic writes and mode 0600, written only by the service. Each record holds the peer fingerprint, public key, last hostname and address, state (`trusted` or `denied`), source (`manual`, `default`, or `peer`), and timestamps. Records are unilateral; either side can create one from the public plane. Pairing is where both sides agree.

`defaults.incoming` controls what happens when another device asks to build here, and `defaults.outgoing` controls what happens when this device wants to build elsewhere. Each is `ask`, `allow`, or `deny`:

| Incoming | Outgoing | Role |
| --- | --- | --- |
| `deny` | `ask` or `allow` | Client only |
| `ask` or `allow` | `deny` | Builder only |
| `ask` or `allow` | `ask` or `allow` | Full peer |
| `deny` | `deny` | Isolated but visible |

Precedence per direction:

1. An explicit manual record wins. A manual trusted record overrides a `deny` default, which gives a deny-by-default allowlist.
2. A record created by an `allow` default is tagged `default`. It keeps key and history, but the live default gates use, so changing the default to `deny` takes effect on the next rebuild without cleanup. `trust revoke-default` removes those records.
3. A neutral device follows the live default.
4. A denied record always wins. Deny beats allow.

`deny` means no prompt and no job. It never hides the device. `skip` is not persisted; it suppresses the current request and is reported as skipped.

### Build plane and pairing

The job API listens on `buildPort` (default 5057) over TLS. TLS is mandatory; there is no plaintext build mode. The server certificate is self-signed and generated from the device identity key at startup. A client verifies that the certificate key matches the fingerprint advertised on the public plane, then pins it after trust.

Client certificates are required. The server reads the client certificate fingerprint and applies the trust records:

- `trusted`: accept the job.
- `denied`: close immediately.
- neutral: begin pairing if the incoming default is `ask` or `allow`; refuse if `deny`.
- manual trusted on the server side: accept regardless of the incoming default.

Pairing is a two-phase flow:

1. The client discovers the builder on the public plane and verifies the info signature.
2. The client applies its outgoing policy. `deny` stops; `ask` creates a pending request; `allow` records a default trust and continues.
3. The client opens TLS to the build port, requires the certificate key to match the advertisement, and presents its own certificate.
4. The server applies its incoming policy. `deny` closes. A neutral client creates a pending request if the incoming default is `ask` or `allow`.
5. The client side approves, skips, or denies; the server side approves, skips, or denies. Both sides must trust to save trust on both sides. If either side denies, the denying side stores a denied record. A skip saves no trust record.
6. The connection proceeds to the job API.

In this implementation, decisions are made through `nix-builder-discovery pending` and `nix-builder-discovery decide <id> trust|skip|deny` on the local control socket. The design describes a per-user agent and an Ojuny desktop dialog; those are not present in this repository. An unanswered request expires after `pairTimeout` (default 60 seconds). The design notes that first contact relies on recognizing the hostname and short ID because a LAN relay could present two different keys; an optional matching code was considered but is not implemented here.

## Build hook, job API, broker, and retry

The NixOS module sets `build-hook` to `nix-builder-discovery hook`. Nix calls the hook when the local machine cannot take a job, such as when `max-jobs` is saturated or the system does not match. A client that wants to build everything remotely can set `max-jobs = 0`, at the cost of local fallback.

The hook implements Nix's build-hook protocol:

1. Read the Nix settings and the job request: system, derivation path, features, input paths, and wanted outputs.
2. Ask the local service for a lease over the control socket. The broker applies trust, role, outgoing policy, busy state, system support, and `waitForBuilders`.
3. No eligible remote: write `# decline`; Nix builds locally.
4. Eligible remotes exist but all are busy: with `waitForBuilders` off, write `# decline`; with it on, write `# postpone` and wait up to `waitTimeout` for a slot.
5. Otherwise write `# accept` plus `nbd:<short-id>`, send the derivation JSON and input/output sets to the service, and follow the job.
6. On success, fetch outputs into the local store and exit zero.
7. On a transport failure, discard the attempt, try to reattach to the same builder for `reconnectGrace` (default 60 seconds), and if the builder is lost start a new attempt on another builder up to `maxAttempts` (default 3).
8. On a genuine build failure reported by the builder, write the log and fail the derivation without retrying.

The lease broker hands out distinct peers to concurrent jobs. It chooses from discovered peers that are not denied by outgoing policy, are accepting, support the needed system, and have capacity. It prefers the peer with the fewest active leases and breaks ties by fingerprint. A lease is tied to the hook's control connection and released when the hook exits or when a prepared job expires. Peers at capacity are skipped so parallel builds fan out across independent builders. `maxConnections` defaults to 1; a builder at its cap advertises `accepting = 0`.

The job API uses ndjson streams. Endpoints are:

- `POST /v1/jobs` with a `JobSpec` containing job ID, system, derivation path, derivation JSON, inputs, outputs, and client peer info. The server rejects a client identity that does not match the TLS certificate fingerprint, checks authorization, enforces the connection cap, starts the job, and streams log and result events.
- `GET /v1/jobs/{id}/attach?offset=<bytes>` to reattach and replay from a log offset.
- `GET /v1/jobs/{id}/outputs` to download exported outputs.
- `DELETE /v1/jobs/{id}` to cancel the job.

A job ID belongs to the client certificate fingerprint that created it; another paired client cannot attach or read it. The server validates the derivation path against the supplied derivation JSON with `nix derivation add` when JSON is present, then runs `nix-store --realise` in a process group as the unprivileged service user with `HOME` set to the state directory. The system Nix daemon supplies sandboxing. A dropped client does not immediately cancel the job; it stays alive for `reconnectGrace`, then the build process group is cancelled and the slot freed. Job logs are kept for attach and limited in memory (1 MiB in the job server).

Output transfer has two modes:

- **Direct mode (default).** The builder exports the output closure with `nix-store --export` and the client downloads it into the runtime directory. The hook imports it with `nbd-import`, a small libstore helper packaged with NBD. The helper exists because `nix-store --import` can deadlock against the build goal's output lock.
- **Cache mode.** When `cacheURL` is set, the builder advertises it in the public payload and the hook pulls outputs with `nix copy --from` instead of downloading an export from the job API.

Inputs are not sent through the job API. The builder must get inputs through its own substituters; with cache mode a builder can use the LAN cache. Input transfer for a builder with no cache is the remaining implementation gap.

Idle policy defaults require an idle local session and AC power when a battery exists. The monitor checks login sessions with `loginctl`, power supply state in `/sys/class/power_supply`, and local builds by looking for `nixbld` processes. `idle.session` and `idle.power` disable those checks. A busy device stays busy while a build or job runs and returns to idle after.

## CLI commands

The CLI talks to the running service over the control socket (default `/run/nix-builder-discovery/control.sock`, overridden by `--socket` or `NBD_CONTROL_SOCKET`):

```console
$ nix-builder-discovery version
$ nix-builder-discovery fingerprint
$ nix-builder-discovery serve
$ nix-builder-discovery hook
$ nix-builder-discovery status
$ nix-builder-discovery peers
$ nix-builder-discovery pending
$ nix-builder-discovery decide <id> trust|skip|deny
$ nix-builder-discovery trust list
$ nix-builder-discovery trust allow <fingerprint>
$ nix-builder-discovery trust deny <fingerprint>
$ nix-builder-discovery trust revoke <fingerprint>
$ nix-builder-discovery trust revoke-default
$ nix-builder-discovery jobs
```

`fingerprint` reads or creates the identity from the state directory (default `/var/lib/nix-builder-discovery`, overridden by `-state-dir` or `NBD_STATE_DIR`) and prints short ID, full fingerprint, and public key. `peers` includes denied and neutral devices because visibility is independent of trust. `trust allow` works for a device that has never prompted, using the fingerprint from discovery. Commands that change trust require the service and fail when it is not running. The service is the single writer of the trust store; CLI, hook, and any future agent read through it.

`serve` accepts the runtime flags corresponding to the module options, including `--state-dir`, `--runtime-dir`, `--hostname`, `--system`, `--info-port`, `--build-port`, `--cache-url`, `--incoming-default`, `--outgoing-default`, discovery flags, `--max-connections`, `--wait`, `--wait-timeout`, `--pair-timeout`, `--reconnect-grace`, `--max-attempts`, `--idle-session`, `--idle-power`, `--control-socket`, `--nix`, and `--log-level`.

## Module options and defaults

| Option | Default | Meaning |
| --- | --- | --- |
| `enable` | `false` | Enable the service, build hook, and firewall rules |
| `package` | package from this flake | Service and CLI source |
| `defaults.incoming` | `"ask"` | Policy for another device asking to build here: `ask`, `allow`, `deny` |
| `defaults.outgoing` | `"ask"` | Policy for building elsewhere: `ask`, `allow`, `deny` |
| `systems` | host system | Systems offered and requested |
| `infoPort` | `5056` | Public info port |
| `buildPort` | `5057` | TLS job API port; must differ from `infoPort` |
| `cacheURL` | `""` | Binary cache for inputs and outputs; empty uses direct export |
| `discovery.ranges` | `[]` | Prefixes scanned for peers; empty requires `discovery.auto` |
| `discovery.auto` | `false` | Use the connected subnet at startup |
| `discovery.interval` | `60` | Seconds between scans |
| `discovery.timeout` | `1500` | Milliseconds per probe |
| `discovery.workers` | `256` | Concurrent probes |
| `idle.session` | `true` | Only offer builds while the local session is idle |
| `idle.power` | `true` | Only offer builds on AC power when a battery exists |
| `maxConnections` | `1` | Concurrent remote jobs accepted |
| `waitForBuilders` | `false` | Wait when every eligible builder is busy instead of building locally |
| `waitTimeout` | `1800` | Seconds to wait for a busy remote |
| `pairTimeout` | `60` | Seconds a pairing request waits for a decision |
| `reconnectGrace` | `60` | Seconds a disconnected job is kept before cancellation |
| `maxAttempts` | `3` | Attempts per derivation after transport failures |
| `controlUsers` | `[]` | Users allowed to use the control socket |
| `stateDir` | `/var/lib/nix-builder-discovery` | Identity and trust store |
| `runtimeDir` | `/run/nix-builder-discovery` | Control socket and output archives |
| `openFirewall` | `true` | Open info and build ports to private, link-local, and unique-local addresses |
| `extraArgs` | `[]` | Extra service arguments |

The module distinguishes systems and ports and writes firewall rules only for private IPv4 ranges, link-local, private IPv6 (`fc00::/7`), and link-local IPv6 (`fe80::/10`). The public info endpoint is intentionally unauthenticated; the build port is gated by TLS and trust.

## Security and threat model

- The public plane is unauthenticated by design. Its data is public and signed by the device key.
- Trust is per device, explicit, and revocable. A lost device should be revoked on every device that trusted it; there is no certificate authority.
- The job API authenticates both sides with certificates pinned to approved fingerprints. An approved client can ask the builder to run derivations, but the builder runs them as its unprivileged service user under the system Nix daemon's sandbox, with no client-supplied Nix options. The client never receives a daemon connection and cannot change daemon settings or disable the sandbox.
- Input-addressed build outputs are trusted wholesale. Nix cannot verify their correctness; a compromised builder can return wrong results. Content-addressed outputs are verifiable by hash. A duplicate-build quorum is not part of this version.
- A signature proves who built a path, not that the path is correct.
- First contact relies on recognizing the hostname and short ID on both screens. A LAN relay can present different keys to each side; a matching code is not implemented in this version.
- Trust is device scoped, not per-user. The build hook runs under the Nix daemon and uses the service's local control socket.

## Limits and current gaps

- This is an early implementation. The two-node VM test passes; the full trust and retry matrix and Ojuny integration are still pending.
- The design specifies a per-user approval agent and an Ojuny desktop dialog. This repository has no agent or GUI binary; pairing is approved with the CLI `pending` and `decide` commands.
- Input transfer for a builder with no cache is not implemented. Direct mode transfers outputs with `nix-store --export` and `nbd-import`; inputs still arrive through the builder's own substituters unless `cacheURL` points to a cache the builder can use.
- Public-IP gating and `trustedNetworks`/`publicIpUrl` options described in the design are not implemented in the current module or service.
- `skip` is not persisted as a trust record and has no TTL-based build-scope suppression store beyond the current request.
- The idle policy covers sessions and battery/AC state; there is no configured time-window policy or CPU threshold in the current module despite design mentions.
- NBD does not use SSH, does not enable SSH, and does not add a trusted user.
- There is no CA, no per-user trust, no Windows or macOS support, and no migration or resumption of an in-flight build after `reconnectGrace` expires. A reconnect during the grace window resumes log streaming and result delivery; after that the attempt is discarded and retried elsewhere.
- A builder process crash loses its active jobs; the client detects the lost connection and retries on another builder.
- Nix only invokes the build hook when local capacity is unavailable, so NBD offloads when a client is busy or the system differs rather than sending every build remotely. Setting `max-jobs = 0` sends everything remotely and removes local fallback.
- Build outputs are only as trustworthy as the builder for input-addressed derivations.

## Sources

- [nix-builder-discovery repository](https://github.com/ojuny-project/nix-builder-discovery)
- Repository documents: `README.md`, `docs/design.md`, `OPTIONS.md`
- Source: `nix/module.nix`, `internal/`, `cmd/nix-builder-discovery/`, `cmd/nbd-build-hook/`
