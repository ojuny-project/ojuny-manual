# nom-cache-discovery

> Status: implemented as a fork of `nix-output-monitor` 2.2.0. The repository carries unit, CLI and rendering checks for cache discovery. An Ojuny field note records that `nom build` resolved sources while the `nom shell` prefetch did not.

## What this covers

`nom-cache-discovery` is the Ojuny fork of `nix-output-monitor`, also called `nom`. It watches Nix build output and draws a live tree of builds, downloads and uploads. The fork adds source resolution for a loopback Nix cache proxy: when Nix shows a download from `127.0.0.1` or another loopback address, `nom` asks the proxy which upstream cache supplied each store path and displays the real source instead of the proxy address.

The Ojuny template installs this fork through its overlay and runs it with the `nix-cache-discovery` LAN cache. This page covers commands, piping, the discovery protocol and current limits.

## Running

The `nom` binary acts as a wrapper for several Nix commands:

```sh
nom build <args>
nom shell <args>
nom develop <args>
nom copy <args>
nom flake <args>
```

The package also provides `nom-build` and `nom-shell` links for `nix-build` and `nix-shell`. The wrapper runs Nix with verbose internal JSON logging, parses the output and passes the command's standard output and exit code through. `nom shell` and `nom develop` run the command twice: once with an exit command to collect and monitor the evaluation, then again for the interactive session. That doubles evaluation time.

For a command that cannot use the wrappers, pipe both output streams:

```sh
nix build --log-format internal-json -v |& nom --json
```

The `&` redirects standard error, which is required. In human-readable mode, `nom` can also parse ordinary Nix output:

```sh
nix build |& nom
```

JSON mode carries more detail and is recommended. In human-readable mode, colored text can be preserved by piping through `unbuffer` from the expect package. The parser passes through output it does not recognize.

`nom` with no arguments reads old-style Nix output from standard input. `nom --json` reads internal JSON output from standard input. `nom --help` and `nom --version` are supported.

## How source discovery works

When the monitored state includes a running or completed download from a loopback host, the fork starts a poller for that host. Only these loopback forms qualify: `127.*`, `localhost`, `[::1]` and `::1`. Non-loopback hosts are left unchanged, and uppercase hostnames or other addresses are not treated as proxies.

The poller requests two paths from the proxy:

- `/.nix-cache-discovery/v1/info`
- `/.nix-cache-discovery/v1/sources`

The info response must contain both `version=1` and `id=`. If it does not, the poller waits and retries. When info matches, the poller fetches the sources response and parses lines of the form:

```text
<32 hex output hash> <source host>
```

The source is a host name or URL recorded by the proxy, such as `cache.nixos.org`, a LAN peer hostname, or `localhost` for a local store hit. The resolver maps the output hash of a store path in the current state to that source and rewrites the host shown for running and completed downloads and for dependency summaries. The proxy address itself is never shown; an unresolved proxy download displays the fallback label `nix-cache-discovery`.

The HTTP client ignores `http_proxy`, `https_proxy` and similar environment variables so loopback proxy requests are always direct. Request timeout is 1 second, refresh interval is 1 second, and a proxy that does not answer info is retried every 5 seconds. HTTP errors are swallowed and leave the fallback label in place. A missing or failed proxy never fails the build.

Each resolver keeps a per-run map of source attributions. The proxy publishes only recent sources, so an attribution once recorded is kept even if the hash drops out of a later sources response. A separate resolver is created for each run, and each run gets its own pollers.

## Ojuny integration

The Ojuny template applies the fork through `inputs.nom-cache-discovery.overlays.default` and installs `nix-output-monitor` as part of the system package set. The template also enables the `nix-cache-discovery` service as the local cache, with the cache exposed on loopback. The `nom` displayed in a build then follows the resolver path above.

Apply template changes with `sudo ojuny rebuild`. Temporary checks can use the flake package directly:

```sh
nix build github:ojuny-project/nom-cache-discovery
./result/bin/nom --version
```

## Reading the display

The tree shows one node per derivation, with dependencies below it. It tries to keep the most relevant part of the graph visible, roughly a third of the terminal. A build appears once in the tree, at its lowest dependency. Running builds, completed builds, planned builds, failed builds, downloads and uploads use distinct symbols and colors. The summary aggregates counts and timing across packages and hosts.

The status line and download table show the resolved upstream source instead of the proxy address. An unresolved loopback download shows `nix-cache-discovery`. Standard local downloads continue to show `localhost`. Build timing history is cached in `$XDG_STATE_HOME/nix-output-monitor/build-reports.csv`.

The graph is meant for terminals with a font that includes the symbols used; the upstream README recommends a Nerd Font and the `foot` terminal. Build timers shorter than one second are hidden to reduce noise.

## Limits

- Source resolution only applies to loopback download hosts recognized by the fork. Downloads from any other host are displayed as Nix reports them.
- The proxy must serve both discovery endpoints and return info containing `version=1` and `id=`. If it does not, `nom` displays the fallback label and the build continues.
- Poll requests are direct, have a 1 second timeout, refresh every 1 second, and retry every 5 seconds after a failed info request. Discovery runs only while the `nom` process is active.
- The display uses the hash to look up a source. A path missing from the sources response shows the fallback label.
- In substitution-only builds, the Downloads table is grouped per host and shows counts; detailed store path names may not appear because there is no derivation tree. This is a display gap in upstream `nom`.
- The `nom shell` prefetch still has an open field observation: an Ojuny session showed `nom build` resolving sources while `nom shell` stayed on the loopback proxy address. Treat `nom shell` source resolution as unverified.
- Upstream limitations still apply: terminal rendering is brittle across terminals and widths, human-readable parsing can misreport numbers, started and completed downloads cannot always be distinguished in human-readable mode, remote build states may appear early, and the program assumes `/nix/store`.
- `nom shell` and `nom develop` evaluate twice, which can noticeably increase build time.
- The fork is based on `nix-output-monitor` 2.2.0. Upstream behavior outside the resolver path matches that version.

## Sources

- [nom-cache-discovery repository README](https://github.com/ojuny-project/nom-cache-discovery#readme)
- [Cache discovery poller](https://github.com/ojuny-project/nom-cache-discovery/blob/main/nix-output-monitor/lib/NOM/CacheDiscovery.hs)
- [Source map rewriting](https://github.com/ojuny-project/nom-cache-discovery/blob/main/nix-output-monitor/lib/NOM/CacheDiscovery/SourceMap.hs)
- [Command wrappers and entry point](https://github.com/ojuny-project/nom-cache-discovery/blob/main/nix-output-monitor/exe/Main.hs)
- [Cache discovery tests](https://github.com/ojuny-project/nom-cache-discovery/blob/main/nix-output-monitor/test/CacheDiscoveryTests.hs)
- [Loopback cache discovery protocol endpoints](https://github.com/ojuny-project/nix-cache-discovery/blob/main/internal/server/sources.go)
- [nix-cache-discovery README](https://github.com/ojuny-project/nix-cache-discovery#readme)
