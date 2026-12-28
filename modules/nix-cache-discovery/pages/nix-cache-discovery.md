# nix-cache-discovery

> Status: tested functional. Applies to nix-cache-discovery 0.1.0. The daemon, discovery, proxy, availability states, signing options, NixOS module, and `ncd` CLI are implemented.

## What this covers

How nix-cache-discovery serves a local Nix store as a LAN binary cache, discovers peers, proxies missing paths from peers and fallback caches, reports and controls availability, exposes the `ncd` CLI, and what the module options and security limits are.

## Purpose

nix-cache-discovery is a Nix binary cache with automatic LAN sharing. Each host runs a daemon that serves its own Nix store, discovers other daemons on configured or automatic local ranges, and proxies paths it does not have locally from live peers and then from configured fallback substituters. It links Nix's `libstore` and `libutil` through a C++ shim adapted from nix-serve-ng.

It is limited to local addresses and can use a public-IP filter so cache sharing stays off unsafe networks. It verifies fallback narinfos and hashes when configured, and can sign narinfos itself.

## Enable through the Ojuny template

Enable `services.nix-cache-discovery` in the Ojuny template configuration, then rebuild:

```sh
sudo ojuny rebuild
```

Example:

```nix
services.nix-cache-discovery = {
  enable = true;
  discovery.ranges = [ "192.168.1.0/24" ];
};
```

At least one discovery range or `discovery.auto = true` is required; the module asserts this. All hosts that should discover each other must use the same `port` (default 5000) and be reachable over it. Multiple independent meshes can use different ports on the same network.

The module creates the `nix-cache-discovery` system user and group, runs the service, sets `NCD_ADDR` to the local port, adds the daemon to Nix's extra allowed users, and configures the host's Nix client to use the local cache:

- `nix.settings.substituters` is forced to the local daemon URL when `exclusive` is true (the default), or prepended to the existing list when false.
- `nix.settings.trusted-substituters` prepends the local URL.
- With `signingKeyFile = null`, `nix.settings.require-sigs` is set to false so the local daemon can handle trust. With a signing key, narinfos are signed and `publicKey` is added to `nix.settings.trusted-public-keys`.
- The firewall opens the port to `allowedClients` prefixes or `discovery.ranges`; with `discovery.auto`, it opens private, link-local, and unique-local ranges only, while the runtime allowlist restricts clients to the connected subnet.

Requirements are NixOS with flakes enabled, a running `nix-daemon`, one reachable TCP port shared by all peers, discovery ranges or automatic discovery, and access to `fallbackSubstituters` unless local and peer stores already have every path. Verify the service and cache info:

```sh
systemctl is-active nix-cache-discovery
curl -s http://127.0.0.1:5000/nix-cache-info
```

The response advertises `StoreDir: /nix/store`, `WantMassQuery: 1`, and `Priority: 30` by default. The daemon package includes both `nix-cache-discovery` and `ncd`; for temporary execution, `nix shell github:ojuny-project/nix-cache-discovery` makes both binaries available.

## How lookup and proxying work

Sources are consulted in order: the local Nix store, live LAN peers, then configured fallback substituters. The daemon rewrites every served narinfo to `Compression: none` and serves NARs uncompressed. When an upstream only has a compressed NAR, the daemon decompresses it in the stream, so a client never sees a compression mismatch between narinfo and NAR. The proxy supports zstd, xz, bzip2, brotli, and uncompressed streams from upstream caches. When all sources are exhausted it answers `404`, so Nix treats the path as unavailable and builds it instead of failing substitution. `503` is reserved for a failed local store where the cache itself cannot answer.

`exclusive = true` makes this daemon the only substituter on the host, so all substitution goes through it and local peers are preferred over public caches. `exclusive = false` prepends the local cache to existing substituters. Running with `exclusive = false` and without signature checks can allow unverified access to regular substituters not configured in nix-cache-discovery; enable signature requirements or keep exclusivity on outside testing.

Proxy requests follow `proxy.timeout` per upstream narinfo attempt (default 30 seconds), retry `proxy.retries` extra times (default 3) on timeout or server error, and can wait up to `proxy.wait` (default 120 seconds) while no source is reachable so a short network drop does not fail a build. Narinfo responses are cached, with a short negative cache for misses.

## Discovery and networks

Discovery probes the configured prefixes on the cache port and requests the daemon info endpoint `GET /.nix-cache-discovery/v1/info`. Local subnets inside configured ranges are scanned first. The total scanned address count is capped at 65536 addresses. Peers score by latency, failures, availability, and misses; a peer that misses repeatedly or cannot be reached is skipped or cooled down until it answers again.

`discovery.ranges` lists the prefixes to scan. `discovery.auto = true` uses the connected network's subnet at startup for both discovery and the client allowlist, ignores explicit ranges, and periodically refreshes the prefix; it waits until a usable local prefix exists. `allowedClients` restricts clients by source prefix and is also the probe set; requests from other addresses get `403`. When `allowedClients` is empty, it defaults to `discovery.ranges`. Loopback clients are always allowed. On a closed trusted-network gate, non-loopback peers are dropped and refused while loopback keeps working.

`trustedNetworks` lists public IP addresses or prefixes where serving and discovery are allowed. When non-empty, the daemon periodically fetches its current public IP from `publicIpUrl` (default `https://api.ipify.org`) every `trustCheckInterval` seconds (default 60). On any other network it stops discovery, clears known peers, and refuses every non-loopback client. Empty disables the check. Verification of fallback narinfos against `trusted-public-keys` is controlled by `verifyFallbackSignatures` (default true). LAN peers are not signature-checked by the proxy because they are trusted by network membership; use signed narinfos and Nix signature enforcement for a stricter deployment.

`signingKeyFile` optionally holds a binary cache signing key. When set, narinfos are signed, `publicKey` is required and added to `nix.settings.trusted-public-keys`, and the module does not force `nix.settings.require-sigs` off. When unset, the module forces `nix.settings.require-sigs` to false and the host trusts the local daemon directly. To make Nix require signatures even without a local signing key, set `nix.settings.require-sigs = true` and configure appropriate trusted public keys. The module's `publicKey` option expects the public half matching `signingKeyFile`.

## Availability states

Every host advertises `availability` in `/.nix-cache-discovery/v1/info` as one of:

- `ready`: usable as a cache source.
- `busy`: temporarily not used by peers; the daemon samples CPU and IO pressure on the block device holding the store and switches between `ready` and `busy`. Peers reporting `busy` are not used as cache sources, while the host still uses peers and fallback caches as a client.
- `no-cache`: not used as a cache source. Peers reporting `no-cache` are skipped. A missing field is treated as `ready`.

Setting `receive-only = true` advertises `no-cache` while the host still consumes peers and fallback substituters. Setting `always-enabled = true` keeps availability `ready` and disables CPU and IO busy sampling; explicit pause and `receive-only` still apply.

`ncd pause [minutes]` advertises `no-cache` until the timer expires or `ncd unpause` runs; without minutes it stays paused until unpaused. `ncd unpause` activates the cache even when `receive-only` is enabled, for the current boot. Runtime pause, unpause, and activation state clears on reboot; `receive-only` and `always-enabled` are the persistent module defaults.

## CLI: ncd

The `ncd` command reads and controls the running daemon:

```console
$ ncd status
$ ncd peers
$ ncd details [peer]
$ ncd pause [minutes]
$ ncd unpause
```

- `status` prints the local daemon URL, instance ID, hostname, port, store directory, priority, trusted flag, availability, peer count, and latency.
- `peers` prints a table of discovered peers with hostname, address, URL, availability, last seen time, and miss count.
- `details [peer]` describes the named peer, or the local daemon when no peer is named. The peer argument matches a discovered peer's hostname or IP address.
- `pause` and `unpause` change runtime availability through the daemon's loopback control endpoint and print the resulting state.

Each subcommand accepts `-addr URL`. Without it, `NCD_ADDR` is used, then `http://127.0.0.1:5000`. The status and availability control endpoints answer loopback requests only, so `ncd` runs on the host that runs the daemon. The NixOS module sets `NCD_ADDR` to the configured port.

## Module options and defaults

| Option | Default | Meaning |
| --- | --- | --- |
| `enable` | `false` | Enable the daemon and host Nix cache wiring |
| `package` | package from this flake | Daemon and `ncd` source |
| `port` | `5000` | Port used to serve the cache and scan peers; must match across peers |
| `listenAddress` | `"0.0.0.0"` | HTTP(S) listener bind address |
| `allowedClients` | `[]` | Client prefixes allowed to connect and the probe set; empty uses `discovery.ranges`; ignored with `discovery.auto` |
| `priority` | `30` | Binary cache priority in `nix-cache-info` |
| `receive-only` | `false` | Advertise `no-cache` while still using peers and fallbacks |
| `always-enabled` | `false` | Stay `ready` and disable CPU/IO busy sampling |
| `fallbackSubstituters` | `[ "https://cache.nixos.org" ]` | Upstream caches after local store and peers |
| `exclusive` | `true` | Make this daemon the only substituter on the host |
| `trustedNetworks` | `[]` | Public IPs or prefixes where serving and discovery are allowed; empty disables the check |
| `publicIpUrl` | `"https://api.ipify.org"` | Plain-text public IP lookup URL used only with `trustedNetworks` |
| `trustCheckInterval` | `60` | Seconds between public IP checks |
| `discovery.ranges` | `[]` | Prefixes scanned for peers; ignored with `discovery.auto`; at most 65536 addresses total |
| `discovery.auto` | `false` | Use the connected subnet for discovery and allowlist |
| `discovery.interval` | `60` | Seconds between discovery scans |
| `discovery.timeout` | `1500` | Milliseconds allowed per probe |
| `discovery.workers` | `256` | Concurrent probes per scan |
| `proxy.timeout` | `30` | Seconds allowed per upstream narinfo request |
| `proxy.wait` | `120` | Seconds a request may wait while no cache source is reachable |
| `proxy.retries` | `3` | Extra attempts per upstream source on timeout or server error |
| `tls.enable` | `false` | Enable TLS for the cache and peer communication |
| `tls.certFile`, `tls.keyFile` | `null` | TLS certificate and key; both required when TLS is enabled |
| `signingKeyFile` | `null` | Optional binary cache signing key; requires `publicKey` |
| `publicKey` | `null` | Public half matching `signingKeyFile`, added to trusted public keys |
| `verifyFallbackSignatures` | `true` | Verify fallback narinfo signatures against trusted public keys |
| `openFirewall` | `true` | Open the cache port to allowed clients or local ranges |
| `extraArgs` | `[]` | Extra daemon arguments |

Module assertions require a non-empty `discovery.ranges` or `discovery.auto = true`, `publicKey` when `signingKeyFile` is set, and both `tls.certFile` and `tls.keyFile` when TLS is enabled. The service runs as the unprivileged `nix-cache-discovery` user with systemd hardening including `ProtectSystem = strict`, `ProtectHome`, `PrivateTmp`, address-family restrictions, and restart on failure.

## Limits and security

- The cache has no user authentication. Any host inside `allowedClients` can read every path in the local store that the daemon can see. The allowlist is the access boundary, not a user credential.
- Discovery ranges are capped at 65536 addresses. A scan range must be contained in an allowed client prefix.
- There is no mutual TLS or client authentication. TLS server support exists through `tls.enable` and cert/key options, but the repository's README still lists TLS as outside scope, and peer probe clients accept self-signed certificates (`InsecureSkipVerify` for HTTPS upstreams). Treat TLS here as transport encryption without identity verification, not as a trust boundary.
- The default public IP lookup uses a third-party service; choose `publicIpUrl` deliberately or leave `trustedNetworks` empty.
- Running `exclusive = false` without signature checks can expose unverified upstream substituters. Enable signing and signature requirements, or keep exclusivity, outside temporary troubleshooting.
- LAN peers are trusted by network membership, not by individual signature checks in the proxy. The module locks Nix signature enforcement off only when no signing key is configured, so a host using default settings trusts its local daemon. Configure `signingKeyFile`, `publicKey`, and `nix.settings.require-sigs` for stricter deployments.
- If `verifyFallbackSignatures` is true and no trusted public keys are configured, the daemon logs a warning and fallback narinfo verification will fail to find a trusted key.
- Status and availability control endpoints answer only loopback requests; `ncd` cannot control a remote daemon over the network.
- Pause and unpause state is runtime only and clears on reboot. `receive-only` and `always-enabled` are the persistent module options.
- The daemon links Nix store libraries through an adapted C++ shim from nix-serve-ng; the BSD 3-clause notice for those files must be kept.
- Windows and macOS are not supported.
- Proxy wait and retry settings trade latency for resilience; keeping `proxy.wait` below the client's stalled-download timeout is important, and a probe timeout below normal Wi-Fi round-trip latency will evict healthy peers.

## Sources

- [nix-cache-discovery repository](https://github.com/ojuny-project/nix-cache-discovery)
- Repository documents: `README.md`, `OPTIONS.md`, `NOTICE`
- Source: `nix/module.nix`, `main.go`, `internal/`, `cmd/ncd/`
