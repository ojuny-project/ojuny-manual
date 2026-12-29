# Services

> Status: implemented in the repository. Optional service pages are off by default.

## What this covers

The service inventory, what is enabled by default, where credentials come
from, how the service registry drives DNS, proxying, firewall and dashboard
entries, and how to add a service following the page and backend split.

## Core defaults

These services are on by default or always on. Default ports are on
[Network](network.md).

| Service | Default | Notes |
| --- | --- | --- |
| `nix-web-gui` | on | Settings and control panel, PAM login |
| Glance | on | Dashboard links and health checks |
| Manual | on | Template manual and upstream Ojuny manual |
| dnsmasq | on | Always enabled, always owns port 53 |
| PostgreSQL | on | Shared database instance, local socket |
| MariaDB | on | Shared database instance, local socket |
| `nix-connect` | on | LAN discovery, pairing and SSH access |
| OpenLDAP | always on | Loopback directory generated from Users page |
| Caddy proxy | on | Generated virtual hosts from the registry |

Base service wiring is on [Home server template](overview.md), and default
ports are on [Network](network.md).

## Applications

| Service | Default | Notes |
| --- | --- | --- |
| Docker | off | Engine and declarative OCI containers |
| Glances | off | Lightweight host overview, enabled via Monitoring |
| Prometheus | off | Metrics, node and blackbox exporters |
| Grafana | off | Prometheus datasource, provisioned dashboard, LDAP login |
| Nextcloud | off | Files, WebDAV, CalDAV, CardDAV, LDAP |
| Collabora Online | off | Editing for Nextcloud |
| Pi-hole | off | Internal ad-blocking DNS in Docker |
| CVE scanner | off | Vulnerability scans of registered flakes |

Monitoring is a single enable switch that turns on Glances, Prometheus and
Grafana. Glances defaults to direct exposure; Prometheus and Grafana are
proxy-only, LAN-restricted and registered in the dashboard. Grafana maps
`admins` to Admin and `users` to Viewer through LDAP. Its admin password and
secret key are generated in `/var/lib/ojuny/grafana/admin.env`. Prometheus
scrapes the node exporter, a blackbox exporter for proxy services, and the VPN
portal statistics when VPN is enabled. The dashboard panels are generated from
`ojuny.monitoring.dashboard.cards` and columns must divide 24.

The CVE scanner runs on its loopback registry port and requires the reverse
proxy. Its state directory is included in server backups. Scanner behavior,
authentication and limits are on `nix-cve` in `nix-cve`.

## Nextcloud and Office

Nextcloud requires the reverse proxy. It uses PostgreSQL with a local database
named `nextcloud` and a same-name user, enables the Calendar, Contacts and
Richdocuments apps, and listens on `127.0.0.1:8085`. Trusted domains include
the internal name, localhost and an optional public host. The backend creates
a `nextcloud` LDAP configuration (`s01`) against the loopback directory and
configures Collabora when Office is enabled.

Office requires both Nextcloud and the reverse proxy. Collabora listens on
port 9980, is registered for the proxy without dashboard or health entries, and
is wired through the Nextcloud Richdocuments app.

The Nextcloud admin password is generated in
`/var/lib/ojuny/nextcloud/admin.env`. Read it with
`ojuny-server password get nextcloud`. Change it in the Nextcloud UI, not with
`ojuny-server password set`.

## Pi-hole

Pi-hole runs as a Docker container and is an internal DNS service; enabling it
also enables Docker. DNS behavior, ports and upstream forwarding are on
[Network](network.md). The web password is generated in
`/var/lib/ojuny/pihole/pihole.env` when `generatePassword` is true (the
default). Print it with `ojuny-pihole-password` or
`ojuny-server password get pihole`; rotate it with
`ojuny-pihole-rotate-password` or `ojuny-server password rotate pihole`.

## Docker

The Docker page controls the daemon, start on boot, adding the primary user to
the `docker` group, automatic `docker system prune` schedule, and a declarative
container table. Container rows map to `virtualisation.oci-containers` and
support `image`, `ports`, `volumes`, `environment` and `autoStart`. The Docker
widget is the main reason the template enables `withOjunyWidgets = true`.

## Media stack

The Media pages provide qBittorrent, Prowlarr, Bazarr, Radarr, Sonarr, Lidarr,
Jellyfin, Seerr and a rescan timer. All are off by default. Shared defaults:

- media root: `/var/lib/ojuny/media`
- downloads: `/var/lib/ojuny/media/downloads`
- config root: `/var/lib/ojuny/media-config`
- shared group: `media`
- qBittorrent WebUI port 8080, subdomain `qbt`

Prowlarr, Radarr, Sonarr and Lidarr use external authentication disabled for
local addresses because Caddy is the access boundary. Jellyfin installs its
LDAP plugin only after media provisioning creates the machine account; before
that, the plugin is kept out so the bootstrap account is not bound to it. The
backend performs that setup automatically after provisioning succeeds; the
repository service documentation still describes setting the plugin up
manually. Transcoding is optional and supports `amf`, `qsv`, `nvenc`, `v4l2m2m`,
`vaapi` and `rkmpp`.

The auto-integrate service (`ojuny.media.integrate`, default true) waits for
services, creates root folders, adds qBittorrent as a download client,
connects Prowlarr to the managers, seeds the configured public indexers and
configures Jellyfin, Seerr and the Jellyfin libraries through their APIs. The
default public indexer list is 1337x, The Pirate Bay, YTS, EZTV, TorrentGalaxy,
LimeTorrents, Internet Archive, Academic Torrents and Nyaa. Credential-based
indexers remain manual. Public indexers can be blocked or unreliable.

A rescan timer (default 6 hours, 5 searches per pass) retries monitored movies
and episodes that are missing on disk and were never queued, with backoff per
item (1 hour, 6 hours, 1 day, 3 days, 7 days). Backup scope for media data is
on [Backup](backup.md).

Seerr runs in Docker on port 5056, defaults to
`ghcr.io/seerr-team/seerr:latest` and reaches Jellyfin, Radarr and Sonarr
through proxied internal names or the Docker bridge gateway when exposed
directly. It requires Docker but not a separate Docker page.

## Build services

Hydra is off by default. When enabled it runs on port 3000, uses the shared
PostgreSQL instance, and creates the `ojuny` project with a declarative jobset
from `ojuny.build.hydra.jobsets`. The default jobset is `ojuny-template`
pointing at `github:ojuny-project/ojuny-template` with a 300 second check
interval and `keepnr = 3`. Incomplete rows (missing name or flake) are ignored
with a warning. The Hydra admin password hash defaults to `!` (locked). The
queue runner uses dynamic PSI scheduling unless `maxJobs` is positive, with
disk-free floors of 20 GiB for the queue and 10 GiB for the evaluator. The
upsert service refreshes the project and jobsets daily.

Cache precedence:

1. `nix-cache-discovery` when `ojuny.build.cache.enable` is true.
2. `nix-serve-ng` when Hydra is enabled and cache discovery is off. Its port is
   opened on the primary interface.
3. No cache when both are off.

Cache discovery behavior, options and limits are on `nix-cache-discovery` in
`nix-cache-discovery`.

## Backup services

The server backup service is off by default. The client restic REST server is
also off by default and listens on port 8000 when enabled. See [Backup](backup.md).

## Exposure and the service registry

Every service backend registers an entry in `ojuny.services`. The registry
field list, exposure modes and proxy defaults are on `Server modules repository`
in `server-modules`; how the registry drives DNS, Caddy, the firewall, Glance
and health checks is on [Network](network.md) and [Home server
template](overview.md).

The Home Server template extends the registry entry with `backup.enable`,
which selects whether a service participates in the server backup scope. See
[Backup](backup.md) for backup paths, excludes and database dumps.

## Service page shape

A settings page is a Nix module file with a `@menu` header, user-facing
`@option` assignments and an import of its matching backend under
`modules/backend/`. The backend declares `options.ojuny.*` and owns derived
services, registry entries, generated records and gated wiring. Menu, option,
widget and module-shape rules are on `Menu and option annotations` in
`settings-menu`.

New services should register themselves in `ojuny.services`, place state under
`/var/lib/ojuny`, add state paths to `ojuny.backup.paths`, use `lib.mkAfter`
when appending shared database names, and keep secrets out of the flake.
Shared PostgreSQL and MariaDB databases should be declared in
`ojuny.databases.postgresql.databases` or `ojuny.databases.mysql.databases`.

## Credentials summary

`ojuny-server password` is the shared helper for generated service passwords
under `/var/lib/ojuny`; the service sections above list commands and
exceptions.

| Service | Login |
| --- | --- |
| Nextcloud, Grafana, Jellyfin | Users page account through LDAP |
| Sonarr, Radarr, Lidarr, Prowlarr, Bazarr | no login prompt; proxy is the access boundary |
| qBittorrent | user `admin`, password from `ojuny-server password get qbittorrent` |
| Pi-hole | web UI password; commands on Pi-hole above |
| Hydra | admin account and Argon2id hash from `ojuny.build.hydra` |
| LDAP bind | `cn=admin,dc=ojuny,dc=lan`, password from `ojuny-server password get ldap` |

## Limits

- No AdGuard Home provider and no OnlyOffice provider.
- Public indexers and auto-integration depend on external service APIs and can
  partly fail; provisioning logs warnings and leaves manual steps.
- Jellyfin LDAP setup is not verified by an end-to-end test in the repository.

## Sources

- [Services documentation](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/docs/services.md)
- [Service shape](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/docs/service-shape.md)
- [Service registry](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/backend/00-registry.nix)
- [Monitoring backend](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/backend/03-services/04-monitoring-backend.nix)
- [Media backend](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/backend/06-media/06-provision-backend.nix)
- [Build backend](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/backend/07-build/01-hydra-backend.nix)
- [Development conventions](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/docs/development.md)
