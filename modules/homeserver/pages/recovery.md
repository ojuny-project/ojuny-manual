# Recovery

> Status: implemented in the repository. No custom factory-reset or disk-replacement flow is provided.

## What this covers

Recovering the panel, SSH access, failed services, Nextcloud and Pi-hole,
LDAP, the VPN portal and client backups. Generic generation rollback, factory
reset and install recovery are on `Lifecycle operations` in `lifecycle` and
`Recovery` in `recovery`.

## Panel and SSH

The panel runs independently from the optional service stack. If an optional
service fails, disable it on its page and apply the change as described in
`Build and rebuild` in `cli`. Panel startup diagnostics, options and login
behavior are on `nix-web-gui` in `nix-web-gui`; template wiring is on
[Home server template](overview.md).

SSH access is provided through `nix-connect`. Its SSH port, key handling and
root/password-login defaults are on `nix-connect` in `nix-connect`; account
edits are on `Users and accounts` in `users`.

## Service recovery

Glance lists enabled services with health checks. Disable a failing service on
its page and apply the change as described in `Build and rebuild` in `cli`.

## Nextcloud

For recovery when LDAP is unavailable, use the generated local `admin` account.
Service behavior and credential commands are on [Services](services.md).

## Pi-hole

If Pi-hole is broken, disable it on its page and apply the change as described
in `Build and rebuild` in `cli`; DNS fallback is on [Network](network.md).
Service and credential commands are on [Services](services.md).

## LDAP and Grafana

The LDAP bridge, generated credential files and Grafana LDAP wiring are on
[Home server template](overview.md). After a credential change, restart Grafana
or apply a rebuild so it reloads the generated configuration. If LDAP contains
no users, set a password on the Users page or in the account module.

## Client backup and VPN recovery

The VPN provisioner retries in a timer. If the WireGuard interface is missing
after enabling VPN, check the `ojuny-vpn-provision.service` unit and timer, the
portal container, the LDAP bind credential and the configured UDP port; see
[Network](network.md) for VPN behavior. The template does not forward a port on
the router.

Client restic repositories and server backup scope are on [Backup](backup.md).
To recover a client repository, restore it from its own storage or point the
client at a restored `/var/lib/ojuny/restic-clients` directory and port 8000.

## Not provided

Generic factory reset, disk replacement and base recovery media are on
`Lifecycle operations` in `lifecycle` and `Recovery` in `recovery`. This
template adds no router port forwarding, disk partitioning, custom factory-reset
flow or recovery UKI beyond the base system.

## Limits

- A generation rollback does not restore user files, imperative service state
  or data in `/var/lib/ojuny`; use [Backup](backup.md) for server data.
- Restoring a backup requires a matching flake, restic password file and, for
  databases, a running PostgreSQL or MariaDB instance.
- Generated secrets under `/var/lib/ojuny` are lost if that directory is not
  backed up or preserved.
- No automatic service restart of the panel is provided beyond the systemd
  unit configuration; panel diagnostics are on `nix-web-gui` in `nix-web-gui`.

## Sources

- [Recovery documentation](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/docs/recovery.md)
- [Web panel backend](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/backend/02-core/02-webui-backend.nix)
- [LDAP backend](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/backend/01-users/03-ldap-backend.nix)
- [VPN backend](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/backend/05-network/03-vpn-backend.nix)
