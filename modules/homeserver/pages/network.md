# Network

> Status: implemented in the repository. Optional VPN is off by default.

## What this covers

Addressing, DNS, Pi-hole, the Caddy reverse proxy, the firewall, WireGuard,
the default ports and how the service registry feeds these layers. It does not
cover router configuration; port forwarding is manual.

## Addressing

The Network page sets DHCP or static IPv4 addressing, the primary interface
(default `eth0`), the static address, prefix, gateway and resolvers, and the
top-level local domain (`ojuny.domain`, default `lan`). Services are addressed
as:

```text
<subdomain>.<server-hostname>.<top-level-domain>
```

Defaults for static addressing are `192.168.1.10/24`, gateway `192.168.1.1`,
and resolvers `1.1.1.1` and `8.8.8.8`. Addressing defaults to DHCP.

## DNS

dnsmasq is always enabled and owns port 53. It generates records for the bare
server name `<hostname>.<domain>` and for every enabled service with
`dns.enable = true`:

```text
<subdomain>.<server-hostname>.<top-level-domain>
```

The record address is `ojuny.dns.address` when set, otherwise
`ojuny.network.address`. Set a static IPv4 address on the Network page or set
`ojuny.dns.address` explicitly. A DHCP address can change and makes generated
records stale; the backend emits a warning when DHCP has no explicit DNS
address.

Additional reverse-proxy subdomains also get DNS records pointing at the
server. The top-level domain is used for all internal names.

### Pi-hole

Pi-hole is optional and internal. It never listens on port 53:

- DNS listens on `127.0.0.1:5335`.
- Web UI listens on `127.0.0.1:8081` when proxied, or `0.0.0.0:8081` when
  direct.
- dnsmasq forwards unknown queries to `127.0.0.1#5335` when Pi-hole is
  enabled; otherwise it forwards to `ojuny.dns.upstreams`.
- Pi-hole forwards to the same upstreams, so there is no loop.
- If Pi-hole is broken, disabling it makes dnsmasq fall back to the DNS page
  upstreams.

## Reverse proxy

Caddy is enabled by default on ports 80 and 443. It generates an internal
virtual host for every enabled service with `expose = "proxy"`,
`proxy.enable = true` and an upstream or port:

```text
<subdomain>.<server-hostname>.<top-level-domain>
```

Internal vhosts are served over HTTP on port 80. A service with `publicHost`
also gets a public vhost. When `ojuny.proxy.tls` is true (the default), public
vhosts are served over HTTPS with Caddy automatic TLS. Set
`ojuny.proxy.acmeEmail` for ACME registration.

A service with `proxy.localOnly = true` (the default) restricts its internal
HTTP vhost to `ojuny.proxy.localCidrs`:

```text
127.0.0.0/8, ::1/128, 192.168.0.0/16, 10.0.0.0/8,
172.16.0.0/12, fc00::/7, fe80::/10
```

Non-LAN clients receive `403`. A `publicHost` vhost is served separately and
is not restricted by `localOnly`. Internal dashboard, manual, Nextcloud,
Prometheus and Grafana vhosts are LAN-only by default.

The proxy backend maps each vhost to `http://127.0.0.1:<port>` unless
`proxy.upstream` is set. Services with `expose = "direct"` are opened on the
primary interface. The bare `<hostname>.<domain>` host redirects to the
dashboard when the dashboard is enabled.

`ojuny.proxy.extraHosts` adds rows of subdomain, IP and port. Each row gets an
internal HTTP vhost restricted to local CIDRs, a DNS record pointing at the
server, and a validated uniqueness check against service hostnames. An empty
row is ignored. Additional subdomains require the reverse proxy.

## Firewall

The Firewall page controls the firewall enable switch, trusted interfaces and
extra TCP and UDP ports. Ports are also derived from the service registry:

- `direct` services open their port on the primary interface.
- `proxy` services use Caddy on 80 and 443.
- `local` services are not opened.
- DNS always opens 53.
- `nix-connect` opens its configured information, control and SSH ports;
  defaults are on `nix-connect` in `nix-connect`.
- Enabled VPN opens its UDP listen port and trusts the WireGuard interface.
- NFS and SFTP have their own firewall rules when enabled.

## WireGuard VPN

The VPN page enables a WireGuard portal rather than a static peer table. When
enabled, it runs the `wgportal/wg-portal:v2` container with host networking and
`NET_ADMIN`, uses the shared Docker engine and manages the host WireGuard
interface. Users sign in with their normal LDAP account and download client
configurations from the portal. The portal listens on `127.0.0.1:8888` by
default and is exposed through Caddy as the `vpn` subdomain.

Settings:

- interface, default `wg0`
- VPN address, default `10.44.0.1/24`
- portal port, default `8888`
- WireGuard UDP port, default `51820`
- optional external endpoint; empty detects the public address when
  `autoEndpoint` is true
- extra client networks in `additionalAllowedIPs`; the VPN network and server
  address are always included
- firewall switch for the UDP port

State lives under `/var/lib/ojuny/wg-portal`, including the SQLite database and
generated configuration. `ojuny-vpn-secrets` generates the portal admin
password and API token in `admin.env`, writes the LDAP-backed configuration and
restarts the container when the configuration changes. `ojuny-vpn-provision`
creates the WireGuard interface; it is retried by a timer every 30 minutes and
runs through a Python helper.

Remote access requires a forwarded UDP port on the router unless an overlay
network is used. The template does not create a port forward.

## Default ports

| Port | Service |
| --- | --- |
| 22 | SSH through `nix-connect` |
| 53 | dnsmasq, always on |
| 80, 443 | Caddy reverse proxy |
| 3000 | Hydra |
| 3002 | Grafana |
| 3306 | MariaDB, local |
| 3893 | OpenLDAP, loopback only |
| 5000 | `nix-serve-ng` |
| 5055 | `nix-cache-discovery` |
| 5056 | Seerr |
| 5060, 5061 | `nix-connect` information and control |
| 5335 | Pi-hole DNS, loopback only |
| 5432 | PostgreSQL, local |
| 61208 | Glances |
| 8080 | qBittorrent |
| 8081 | Pi-hole web UI |
| 8082 | Glance |
| 8083 | Manual |
| 8085 | Nextcloud internal |
| 8096 | Jellyfin |
| 8787 | `nix-web-gui` |
| 8789 | CVE scanner, loopback only |
| 8888 | WireGuard portal, loopback only |
| 9090 | Prometheus |
| 9980 | Collabora internal |
| 51820/UDP | WireGuard |

## Limits

- DNS records are only as stable as the configured address; DHCP needs an
  explicit `ojuny.dns.address`.
- Internal vhosts are plain HTTP; HTTPS is only automatic for public vhosts.
- The repository `docs/network.md` describes an earlier static WireGuard key
  and peer-table shape. The current source uses the LDAP-backed wg-portal
  container and generates its configuration.
- The VPN provisioner retries in the background, so enabling VPN does not
  guarantee the interface exists at the first activation.

## Sources

- [Network documentation](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/docs/network.md)
- [DNS backend](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/backend/05-network/04-dns-backend.nix)
- [Proxy backend](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/backend/05-network/05-proxy-backend.nix)
- [Firewall backend](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/backend/05-network/02-firewall-backend.nix)
- [VPN backend](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/backend/05-network/03-vpn-backend.nix)
