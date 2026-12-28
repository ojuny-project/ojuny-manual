# Networking

> Status: implemented in the template modules and CLI; described from source and docs. No live network session or WireGuard import is recorded for this manual page.

## What this covers

The Networking page in `nix-settings-gui`: NetworkManager, Wi-Fi power saving, DNS, the firewall, static host entries, and the WireGuard profile folder. It also covers the `ojuny network`, `ojuny wifi`, and `ojuny vpn` runtime commands, the Console and Home Server variants, and the limits of runtime changes.

## Settings page layout

The desktop template page is `modules/07-system/02-networking.nix`, in the `07-System` category with order 20. It declares `system-networking`, which imports `system-deploy-rs` and the permanent `system-networking-backend` module. The Console template uses the same controls at `modules/05-system/04-networking.nix` in category `05-System`.

Changes on the page are staged until Save. After saving, activate them with:

```sh
sudo ojuny rebuild
```

`sudo ojuny rebuild boot` sets the next boot default without switching immediately.

## NetworkManager and Wi-Fi

- **NetworkManager** (`networking.networkmanager.enable`) is on by default and owns connections and device state. The Console template also sets `dhcpcd` and `useDHCP` defaults off while NetworkManager is enabled, so a second DHCP client does not run on the same interface.
- **Wi-Fi power saving** (`networking.networkmanager.wifi.powersave`) is on by default. Disable it to fix stuttering on some Wi-Fi cards.
- **DNS servers** (`networking.nameservers`) is empty by default, so resolvers come from DHCP. Add static resolvers to override.
- **Domain** (`networking.domain`) sets the local DNS search domain.
- **Ethernet MAC address** is a hidden option, defaulting to `stable`. A hidden option appears only while the Advanced toggle is on. It accepts a spoof value such as `02:00:00:00:00:01`.
- **Predictable interface names** is hidden and on by default, producing names such as `enp1s0` instead of `eth0`.

The Console template also enables `nix-web-gui` on port 8787 as its settings surface, bound to all interfaces with the firewall port open by default. Sign in with a `wheel` account; restrict the listen address or close the firewall port for local-only access. `nix-connect` is enabled by default for LAN discovery and management.

## Firewall and static hosts

The **Firewall** group is under `networking.firewall`:

| Control | Default | Notes |
| --- | --- | --- |
| Firewall | on | Enables the NixOS firewall. |
| Open TCP ports | empty | Only shown while the firewall is on. |
| Open UDP ports | empty | Only shown while the firewall is on. |
| Trusted interfaces | `[ "virbr0" ]` | Interfaces that bypass filtering. |
| Log refused connections | on, hidden | Visible with Advanced on. |

The **Static hosts** table is advanced and maps `ojuny.networking.hosts` entries to `networking.hosts` in `/etc/hosts`. Each row has an `address` and space-separated `hostNames`. The page shows the table with Add/Remove controls; leave it empty when no extra entries are needed.

## WireGuard profile folder

The VPN group watches a folder for WireGuard `.conf` files and imports them into NetworkManager:

| Control | Option | Default |
| --- | --- | --- |
| WireGuard profile folder | `ojuny.vpn.wireguard.enable` | on |
| Profile directory | `ojuny.vpn.wireguard.directory` | empty, which uses the primary user's `~/.config/ojuny/wireguard` |
| Connect VPN at boot | `ojuny.vpn.wireguard.autoconnect` | off |
| Profile at boot | `ojuny.vpn.wireguard.autoconnectProfile` | empty, which uses the first profile |

A leading `~` or `~/` in the directory is expanded to the primary user's home. The directory is created with mode `0700` for the primary account. The backend runs a systemd path unit on `PathChanged` and a oneshot service after NetworkManager starts.

For each `.conf` file, the importer records a checksum under `/var/lib/ojuny/wireguard-imported`. A new or changed file is imported with `nmcli connection import type wireguard file`, and the connection is renamed to the file stem. A removed file causes the matching NetworkManager connection and marker to be deleted. Imported profiles appear in the Dux Modular Shell VPN panel and in NetworkManager.

With **Connect VPN at boot** on, the named profile, or the first managed profile when the name is empty, gets autoconnect and priority 100. Other VPN and WireGuard connections have autoconnect disabled and priority 0, so only one tunnel starts at boot. With it off, managed profiles are set not to autoconnect.

## Runtime commands

`ojuny` wraps `nmcli` for network and VPN control. These commands change the running system only; they do not edit Nix files, and a reload or rebuild may discard the change.

```sh
ojuny network status
ojuny network list
ojuny network connect <name>
ojuny network disconnect <device>
ojuny network enable
ojuny network disable
```

Wi-Fi commands:

```sh
ojuny wifi status
ojuny wifi list
ojuny wifi scan
ojuny wifi connect <ssid> [password]
ojuny wifi disconnect
ojuny wifi enable
ojuny wifi disable
```

VPN commands:

```sh
ojuny vpn status
ojuny vpn list
ojuny vpn up <name>
ojuny vpn down <name>
ojuny vpn import <file>
ojuny vpn import --dir <path> <file>
```

`ojuny vpn import` requires a `.conf` source file, copies it with mode `0600` into the watch directory, and confirms before overwriting an existing file. Put `--dir` before the file when overriding the directory. The target directory comes from `--dir`, then `OJUNY_WIREGUARD_DIR`, then the flake's `ojuny.vpn.wireguard.directory` when configured, then `$XDG_CONFIG_HOME/ojuny/wireguard`. NetworkManager picks up the copied profile from the folder.

Related commands:

```sh
ojuny modem status
ojuny modem list
ojuny bluetooth status
ojuny radio list
ojuny service status NetworkManager
ojuny logs NetworkManager --since "10 min ago"
```

`ojuny service` and `ojuny logs` target the user manager unless run as root; pass `--system` for system-scope read checks, and prefix `sudo` for mutating system services. `ojuny status --json` includes `network.state` and `network.wifi` from NetworkManager.

Persistent values belong on the Networking page or in the flake, then a rebuild. `ojuny settings networking` opens the GUI with a page pattern, and `ojuny raw-settings networking` opens the matching module in an editor.

## Console and Home Server variants

The Console template uses the same NetworkManager, firewall, DNS, hosts, and WireGuard folder controls. Its extra networking rules include marking a selected Wi-Fi Direct interface unmanaged for Miracast, and the default `nix-web-gui` and `nix-connect` exposure described above.

The Home Server template has its own Network and DNS pages:

- `dnsmasq` is always enabled on port 53 and owns DNS. The top-level domain defaults to `lan`. Services get `<subdomain>.<hostname>.<domain>` records pointing at `ojuny.dns.address` or the primary IPv4 address. Use a static IPv4 address or set the DNS address explicitly, because DHCP can change the address and make records stale.
- Pi-hole is optional and internal: DNS listens on `127.0.0.1:5335`; its web UI listens on `127.0.0.1:8081` when proxied or `0.0.0.0:8081` when direct. `dnsmasq` forwards unknown queries to Pi-hole when enabled, otherwise to the DNS page upstreams; Pi-hole forwards upstream, so there is no loop. Pi-hole never listens on port 53.
- Caddy is enabled by default. Each enabled service with `expose = "proxy"` gets an internal HTTP virtual host on port 80; a service with `publicHost` also gets a public host, with HTTPS and automatic TLS when `ojuny.proxy.tls` is true and an ACME email is set. `proxy.localOnly` restricts an internal host to configured local CIDRs and returns `403` outside them.
- Firewall ports derive from `ojuny.services`: `direct` services open their port on the primary interface, `proxy` services use Caddy on 80/443, `local` services are not opened, DNS opens 53, and `nix-connect` opens its information/control ports and SSH.
- Server WireGuard is optional and disabled by default: interface `wg0`, server address `10.44.0.1/24`, UDP port `51820`, and key material outside the flake under `/var/lib/ojuny/wireguard` or `/var/lib/ojuny/wg-portal` with restrictive permissions. Nix does not create the device key; remote access needs a forwarded UDP port unless an overlay is used.

Notable default server ports include 22 SSH, 53 DNS, 80/443 Caddy, 5000 `nix-serve-ng`, 5055 `nix-cache-discovery`, 5060/5061 `nix-connect`, 51820/UDP WireGuard, and 8787 `nix-web-gui` on the Console template.

## Limits

- Runtime `ojuny network`, `wifi`, and `vpn` commands act on the running NetworkManager state and may be discarded by a reload or rebuild. They are not configuration.
- `ojuny` does not edit Nix files and does not escalate privileges; system mutations need `sudo`, and missing backend tools exit 3.
- WireGuard import depends on NetworkManager and the watched folder. The importer manages VPN and WireGuard connections' autoconnect setting when **Connect VPN at boot** is enabled, so manually configured VPN profiles can also be affected.
- The attended and unattended installers do not configure Wi-Fi; use a wired connection for an online install, then join wireless networks from the control center or with `ojuny wifi`.
- Firewall port controls are plain lists; opening a port on an untrusted network needs care, and a trusted interface bypasses filtering.
- Home Server service records can go stale in DHCP mode. `dnsmasq` port 53 is reserved for the server template; optional Pi-hole modules must not claim it.
- No live NetworkManager, WireGuard import, Console LAN, or Home Server DNS session is recorded for this manual page.

## Sources

- [Template Networking page](https://github.com/ojuny-project/ojuny-template/blob/main/modules/07-system/02-networking.nix)
- [Template networking backend](https://github.com/ojuny-project/ojuny-template/blob/main/modules/backend/01-system/02-networking-backend.nix)
- [WireGuard import script](https://github.com/ojuny-project/ojuny-template/blob/main/modules/backend/01-system/wireguard-import.sh)
- [Console Networking page](https://github.com/ojuny-project/ojuny-console-template/blob/main/modules/05-system/04-networking.nix)
- [Home Server network docs](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/docs/network.md)
- [ojuny CLI user guide](https://github.com/ojuny-project/ojuny-cli/blob/main/docs/user.md)
- [ojuny CLI reference](https://github.com/ojuny-project/ojuny-cli/blob/main/docs/cli-reference.md)
- [ojuny CLI network handlers](https://github.com/ojuny-project/ojuny-cli/tree/main/src/ojuny-cli/lib/subtrees)
- [First boot notes](https://github.com/ojuny-project/ojuny-manual/blob/main/modules/mainline/pages/first-boot.md)
