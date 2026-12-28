# nix-cve

> Status: M0 through M5 complete. Applies to nix-cve 0.1.0. The scan engine CLI, worker with persistence and diff helper, web panel with PAM authentication, NixOS module, and advisory mitigation suggestions are implemented. Some module options and panel diff output are not wired yet; see Limits.

## What this covers

What nix-cve does, how to enable it through the Ojuny template, how the panel, scan engine, worker, PAM authentication, CLI, theme, and NixOS module work, and what the current limits and security properties are.

## Purpose

nix-cve is a web panel that scans the NixOS configurations of registered public flakes for vulnerabilities and shows findings per flake and host. It is built around `vulnxscan`/`sbomnix`, Grype, OSV, and Vulnix: register a public flake by git URL, and the scan engine evaluates every `nixosConfigurations.<host>` output it exposes, scans each runtime closure, and indexes findings by severity, package, CVE description, fix state, dependency chain, and scanner agreement.

A registered flake is scanned for every NixOS configuration host it exposes; there is no separate host choice when adding it. The sidebar lists registered flakes, and the flake detail page groups findings per host. Findings are closure-based: they show that a vulnerable package is present in the closure, not that it is reachable or exploitable. Mitigation suggestions are advisory and never apply changes.

## Enable through the Ojuny template

Add the module through the Ojuny template configuration and enable the service, then rebuild:

```sh
sudo ojuny rebuild
```

Example:

```nix
services.nix-cve = {
  enable = true;
  listenAddress = "127.0.0.1";
  port = 8788;
  allowedGroups = [ "wheel" ];
  anonymousView = false;
  worker.enable = true;
  scanInterval = 21600;
};
```

The module asserts that `nix.settings.experimental-features` includes both `nix-command` and `flakes`. It creates the `nix-cve` system user and group and a state directory at `/var/lib/nix-cve` (mode 2770, group `nix-cve`) so the root web process and unprivileged worker can share the SQLite database and WAL files. It creates a one-shot migration service that runs `nix-cve admin migrate` before the web and worker services. The web service runs as root with group `nix-cve` so PAM can read the system account database; the scan worker runs as the `nix-cve` user (by default). The module declares `security.pam.services.system-auth` and creates the `nix-cve` PAM service with auth, account, password, and session includes. It writes `/etc/nix-cve/theme.css`, sets the service environment, and adds the CLI package to the system path when `cli.enable` is true.

Enable it on an Ojuny home server or another template host when the server should continuously scan public flakes. For trying the panel without a host configuration, run the demo from a checkout:

```sh
nix run .
```

The demo panel serves `http://127.0.0.1:8788/` with authentication disabled, an ephemeral state directory removed on exit, and an in-process worker enabled. It always binds loopback; `--no-auth` is rejected on a non-loopback address. Enter a shell with the CLI on `PATH` using `nix shell .` from the checkout.

## Web panel

Login uses PAM against the device accounts and is gated by `allowedGroups` (default `["wheel"]`). The sidebar shows Overview, Flakes, Add flake and Configure for administrators (members of an allowed group), and an account area with login or logout. When anonymous read-only mode is on, unauthenticated visitors can read the overview, flake list, and flake detail pages, but cannot add, rescan, remove, dismiss, or configure.

Pages and actions:

- **Overview** shows totals for registered flakes, scans, and findings from the latest successful scan of each flake, plus recent scans.
- **Flakes** lists each registered flake with its scanned hosts, latest scan status and time, and finding count. Administrators can add a public flake git URL or remove a flake and all its scans.
- **Flake detail** shows the flake URL, added-by, creation time, next scan time, host count, finding count, median and highest severity. Findings are grouped per host from that host's newest successful scan, and within a host grouped by package with median severity, versions, issue count, and dependency chains. Each issue expands to show the CVE id, severity, package version, contributing scanners and count, description when available, fix state, fixed versions, patch state, dismissal comment when whitelisted, reference URL, store and derivation paths, and suggested mitigations with copyable snippets. Administrators can dismiss an issue with a required comment and optional expiry date.
- **Scan history** lists scans with host, status, trigger, start and finish times, and error. Administrators can trigger a rescan and remove the flake.
- **Configure** (administrators only) toggles anonymous read-only view, sets the scan interval in seconds, and sets retention scans per flake.

Scanner output is translated into plain-language labels such as "Fix available", "No fix available", or "Patch naming this CVE present on all components". `no_component_match` means there is no patch-name evidence; it does not mean the package is unpatched. Missing descriptions and CVSS scores are filled from OSV, and from NVD when `NVD_API_KEY` is set for the worker. Enrichment is cached for 7 days.

## Scan engine

The scan pipeline validates the URL, fetches and locks the flake with network access, evaluates offline, runs `vulnxscan`, and parses structured artifacts into findings.

### Accepted flakes

Accepted flake references are `github:owner/repo`, `gitlab:owner/repo`, `git+https://...`, and `https://...`. Local paths, `path:`, `file:`, `git+file:`, `ssh:`, `git+ssh:`, `http:`, `git:`, `git+http:`, and dirty references are rejected. HTTPS trailing slashes are trimmed and duplicate URLs are rejected by the database.

### Discovery, evaluation, and scan

1. `nix flake metadata --json` fetches and locks the flake with network access.
2. An offline evaluation lists `nixosConfigurations` hosts. A flake with no NixOS configurations fails.
3. For each host, an offline evaluation obtains `nixosConfigurations.<host>.config.system.build.toplevel.drvPath`. Import-from-derivation is disabled by default; if Nix reports that evaluation needs IFD (for example a flake generating stylix assets), the same offline evaluation is retried once with IFD enabled. `--allow-ifd` forces IFD on from the start.
4. `vulnxscan` runs on `<flake>#nixosConfigurations.<host>.config.system.build.toplevel` with `--format sarif --out vulns.sarif --evidence-out evidence.json` in a per-host artifact directory. A CSV report is recorded if produced.
5. Parsers read `vulns.csv` when present, `vulns.sarif`, and `evidence.json`. Console output is never parsed.
6. Dependency chains are computed best effort with `nix why-depends` from the toplevel to each distinct store path referenced by findings, up to 200 paths, with a 5-second timeout per call. Failures skip the chain rather than aborting the scan.

The default per-subprocess timeout is one hour. Artifacts and metadata live under `services.nix-cve.stateDir` in per-flake and per-host directories. Evaluation runs offline in the worker process, which is a dedicated unprivileged user; fetches and scans execute as subprocesses of that worker, never in the web process.

## Worker and persistence

`nix-cve worker` runs the scheduling loop. State lives in SQLite with migrations for flakes, scans, findings, dismissals, settings, sessions, job leases, job runs, provenance columns, and CVE enrichment cache. Raw SBOM/CSV/SARIF/evidence artifacts remain on disk, and the database indexes them.

Worker behavior:

- The loop polls every 30 seconds and acquires a database lease (`kind = worker`) valid for the one-hour scan timeout plus five minutes. Only one worker runs a round; if the lease is held elsewhere, the round is skipped.
- Stale scans are failed; due flakes are scanned up to `maxConcurrentScans` per round.
- Each flake's hosts are sorted for stable ordering. A discovery failure records a failed scan without a host and marks the flake failed. Every host is scanned; a host failure marks the flake failed.
- On success, findings are inserted and the scan finishes as `ok`; the flake is scheduled for the next interval. On failure, the flake gets exponential backoff capped at 24 hours and increments its failure count.
- After a successful host scan, advisory metadata is enriched from OSV and optionally NVD (`NVD_API_KEY`), with a 7-day cache. Enrichment is best effort and never fails the scan.
- Retention deletes scans beyond the configured count (default 20) and removes their artifact directories only when they are inside the state directory.
- The worker crate includes a per-host `scan_diff` helper comparing findings against the previous successful scan of the same flake and host, producing new, persisting, resolved, and carried entries. It is tested, but the current worker loop and panel do not surface these counts; see Limits.

The repository also has a diff helper and CVE enrichment cache; coverage includes NixOS VM tests for the panel PAM allow/deny flow, anonymous mode, schema presence, and worker service startup.

## CLI commands

The `nix-cve` binary has these subcommands:

```console
$ nix-cve serve [options]
$ nix-cve worker
$ nix-cve scan <flake-url> [--json] [--allow-ifd]
$ nix-cve admin migrate
$ nix-cve admin enrich <advisory-id>...
$ nix-cve admin export-whitelist --flake-id <id> [--out FILE]
```

With no subcommand, `nix-cve` starts the local demo panel (`serve` with `--no-auth --ephemeral --worker`). `serve` options include:

| Flag | Default | Meaning |
| --- | --- | --- |
| `--pam-service` | `nix-cve` | PAM service for device account login |
| `--session-ttl-secs` | `43200` | Browser session lifetime |
| `--secure-cookie` | false | Mark the session cookie Secure |
| `--listen` | from `NIX_CVE_LISTEN`, default `127.0.0.1:8788` | Listener address and port |
| `--no-auth` | false | Disable authentication; rejected on non-loopback |
| `--ephemeral` | false | Use a throwaway state directory removed on exit |
| `--worker` | false | Run the scan worker in the same process |

`nix-cve serve` without `--no-auth` checks that `/etc/pam.d/<pam-service>` exists and fails with a clear error if the PAM service is not installed. `nix-cve scan` performs a one-shot scan of every host in a flake and prints a summary or JSON. `admin migrate` creates or migrates the database. `admin enrich` fetches and caches OSV/NVD metadata for given advisory IDs. `admin export-whitelist` exports active dismissals for a flake as a `vulnxscan` whitelist CSV with columns `vuln_id,package,version_local,version_local_regex,comment`, skipping expired dismissals.

## Authentication and sessions

Login is a server-rendered form posting username and password to `/login`. `PamAuthenticator` runs PAM `authenticate` and `acct_mgmt` on a blocking thread using the configured PAM service. The service includes `system-auth` for auth, account, password, and session. That shared stack brings the host's PAM defaults, including account expiry, and inherits faillock, MFA, LDAP, or Kerberos modules if the operator adds them to `system-auth`; the repository provisions only the default stack.

A per-username in-memory throttle locks an account for five minutes after five failures within five minutes. Throttled logins show a retry message; failed credential messages avoid revealing whether the username exists.

Sessions are stored in the SQLite `session` table, so they survive restarts, and contain a 32-byte random session ID and CSRF token (hex encoded), the username, groups captured at login, and expiry. The cookie is `nix_cve_session`, HttpOnly, SameSite=Strict, Path=/, with `Max-Age` equal to the TTL; it gets `Secure` only with `--secure-cookie`. State-changing forms include and verify the per-session CSRF token in constant time. Logout destroys the session row and clears the cookie. There is no login attempt Origin check or HTTP security header layer in the current web server.

Administrators are sessions whose captured groups intersect `allowedGroups`; an empty `allowedGroups` makes every authenticated user an administrator. All authenticated users share one server-wide flake list; there is no per-user ownership or multi-tenant separation. Anonymous read-only access is a single global setting, configurable in the panel and defaulted by the module.

## NixOS module options and defaults

| Option | Default | Meaning |
| --- | --- | --- |
| `services.nix-cve.enable` | `false` | Enable the web service, migration service, and worker |
| `package` | flake package | nix-cve binary and wrapped scanning tools |
| `listenAddress` | `"127.0.0.1"` | Web listener address |
| `port` | `8788` | Web listener port |
| `openFirewall` | `false` | Open the port when the address is not `127.0.0.1` |
| `allowRemote` | `false` | Permit a non-loopback address; requires non-empty `allowedGroups` |
| `allowedGroups` | `[ "wheel" ]` | Groups allowed to add and configure flakes and dismiss findings |
| `pamService` | `"nix-cve"` | Declared PAM service name |
| `anonymousView` | `false` | Default anonymous read-only mode |
| `stateDir` | `/var/lib/nix-cve` | SQLite database and scan artifacts |
| `scanInterval` | `21600` | Default scan interval in seconds (6 hours) |
| `maxConcurrentScans` | `1` | Maximum concurrent scans per worker round |
| `retentionScans` | `20` | Declared retention option; see Limits on wiring |
| `secureCookie` | `false` | Declared cookie flag option; see Limits on wiring |
| `theme.palette` | `{}` | Explicit CSS colour overrides |
| `theme.extraCss` | `""` | CSS appended to the generated theme |
| `cli.enable` | `true` | Add the CLI to system packages |
| `worker.enable` | `true` | Run the separate scan worker service |
| `worker.user` | `"nix-cve"` | User the scan worker runs as |

The module assertions require a loopback `listenAddress`, or `allowRemote = true` together with a non-empty `allowedGroups`; and require `nix-command` and `flakes` in `nix.settings.experimental-features`. The web service and worker both run with `ProtectSystem = strict`, `ReadWritePaths = [ stateDir ]`, `PrivateTmp = true`, and a `0007` umask. The web service also sets `ProtectHome = "read-only"` and `NoNewPrivileges = false` for PAM. The migration oneshot runs as `nix-cve` before both services.

The module sets environment variables for state directory, SQLite URL (`sqlite://<stateDir>/nix-cve.db?mode=rwc`), listen address, allowed groups, anonymous default, scan interval, max concurrent scans, and theme CSS path. In the current module, the web service starts `nix-cve serve` without CLI flags, and the environment does not carry `pamService`, `secureCookie`, or `retentionScans`. Those declared options are therefore not wired into the service: the default PAM service name `nix-cve` is used, cookies are not forced Secure, and retention comes from the database `retention_scans` setting (default 20, editable in Configure).

## Theme

The panel ships a built-in Nord base16 palette and serves CSS at `/theme.css`. The NixOS module generates `/etc/nix-cve/theme.css` and sets `NIX_CVE_THEME_CSS`. If `services.nix-cve.theme.palette` is non-empty, each key becomes a CSS custom property `--<key>` with its hex value. Otherwise, when stylix is enabled on the host, the module maps `config.lib.stylix.colors` base00, base01, base02, base04, base05, base0D, and base08 onto panel variables. `theme.extraCss` is appended in either case. When the generated stylesheet is empty or missing, the server falls back to the built-in Nord theme.

## Limits

- Only public flakes are supported: `github:`, `gitlab:`, `git+https://`, and `https://`. Local paths, file, ssh, plain HTTP, git, and dirty references are rejected. Only `nixosConfigurations` outputs are scanned; other outputs are ignored.
- Findings are closure-based and do not prove reachability or exploitability. Heuristic CPE and OSV matching produce false positives. Dismiss findings with a comment and optional expiry; dismissals are exported as a `vulnxscan` whitelist.
- nix-cve does not keep its own CVE database, package mapping, or version comparison; it invokes the pinned tools and parses their CSV, SARIF, and evidence JSON. Tool output changes can affect parsing.
- Mitigations are suggestions only. nix-cve never edits a flake, rebuilds, or applies a change to a system. Applying a mitigation is a manual edit and rebuild by the operator.
- The dependency chain is best effort, capped at 200 distinct store paths per host with a five-second timeout each; missing paths or failed `nix why-depends` calls leave the chain absent.
- Evaluation runs offline but can still trigger sandboxed builds when IFD is retried or allowed. The default worker service hardening covers filesystem and temp isolation, but it does not include the extra memory, CPU, or network-isolation limits described in the plan.
- The worker crate has a scan diff helper comparing a scan with the previous successful scan of the same flake and host, and tests cover it. The current worker loop does not persist or surface diff counts, and the panel does not show new, persisting, or resolved counts; it shows the latest successful scan per host and scan history.
- `retentionScans`, `secureCookie`, and `pamService` are declared module options but are not passed to the current service command or environment. Use the Configure page for retention and scan interval; the default PAM service is `nix-cve`; the cookie is not marked Secure unless the service is started with the flag outside this module.
- `anonymousView` is only a default after first use: the Configure setting stored in the database wins once set.
- All authenticated users share one flake list and all administrators can add, remove, dismiss, and configure. There is no per-user ownership, role hierarchy, or multi-tenant isolation.
- The web service runs as root for PAM, as in nix-web-gui. There is no built-in TLS; exposing the panel beyond loopback requires a TLS reverse proxy and `allowRemote = true` with a non-empty `allowedGroups`.
- The default demo disables authentication, uses an ephemeral database, and is loopback-only by construction. Do not reuse `--no-auth` for a remote listener.
- The PAM stack inherits modules configured on `system-auth`, but MFA, faillock, LDAP, and Kerberos are not provisioned or tested by this repository.
- NVD enrichment requires `NVD_API_KEY`; without it NVD is skipped and OSV results are used. Enrichment failures are logged and do not fail scans.
- One concurrent scan is the default because scans build and evaluate closures; raise `maxConcurrentScans` only when the host has capacity.
- The SQLite database and WAL files are group-writable between root and `nix-cve`; keep `stateDir` on persistent storage and preserve its permissions.

## Security model

Public flake code is treated as untrusted. Fetch happens with network access, evaluation runs offline with import-from-derivation disabled unless needed, and all work happens in the unprivileged worker process, never in the web process. The web process runs as root only for PAM and shares the database directory with group `nix-cve`. The PAM service uses the host's `system-auth` stack. Sessions are server-side database rows with HttpOnly SameSite cookies and per-session CSRF tokens; login throttling limits password guessing. Logout removes the session from the database. The SQLite session table survives service restarts until expiry. Scan artifacts are restricted to the state directory, and retention only removes directories that resolve under the state directory.

Because the panel is designed for a trusted local administration network or a TLS reverse proxy, operators should keep it on loopback unless they set `allowRemote`, configure allowed groups, and place TLS and proxy hardening in front. Anonymous mode should be used only for read-only sharing.

## Sources

- [nix-cve repository](https://github.com/deniswernert/nix-cve)
- Repository documents: `README.md`, `PLAN.md`, `docs/ojuny-integration.md`, `docs/mitigations.md`
- Source: `nix/module.nix`, `crates/nix-cve-cli/`, `crates/nix-cve-scan/`, `crates/nix-cve-worker/`, `crates/nix-cve-web/`, `crates/nix-cve-db/`
