# Backup

> Status: implemented in the repository. Server backups and the client backup server are off by default.

## What this covers

Server-side restic backups, targets, schedule, retention, database dumps,
the client `/home` backup endpoint, secret handling and restore. It does not
cover client restic patch configuration beyond the repository URL and
append-only constraint.

## Server backups

The Backup page controls:

- enable, default off
- snapshot tag, default `ojuny-server`
- paths, default `/etc` and `/var/lib/ojuny`
- excludes, default `/var/lib/ojuny/restic` and `**/.cache`
- database dumps, default on
- dump directory, default `/var/lib/ojuny/backup/dumps`

When enabled, each enabled target becomes a `services.restic.backups` entry
with `initialize = true`, a `backupPrepareCommand` and prune options. The unit
runs as a systemd service with access to `util-linux` and `openssl` in its path.

### Targets

Targets are table rows on the Backup targets page:

- name
- repository path or URL
- password file
- enable

The default target is named `local`, repository `/var/lib/ojuny/restic`, with
password file `/var/lib/ojuny/restic-password`. A target repository can be a
directory on a local disk or mounted share, or a restic URL such as `sftp:` or
`s3:`. If the repository is an absolute path, it is automatically added to the
exclude list so a repository does not back itself up. The password file is
created with mode 0600 and a random base64 password when it is missing. Target
names must be unique and every target needs a name, repository and password
file.

You can place the repository on a mounted backup disk or network share, for
example `/mnt/backup/restic` or `/mnt/nas/restic`, or point the row at a restic
URL. The template does not upload to a cloud provider by default.

### Database dumps

When database dumps are enabled, the prepare command writes:

```text
<dumpDir>/postgresql.sql
<dumpDir>/mysql.sql
```

PostgreSQL is dumped with `pg_dumpall` as the `postgres` user when PostgreSQL
is enabled. MariaDB is dumped with `mysqldump --single-transaction --quick
--all-databases` when MariaDB is enabled. The dump directory is created with
mode 0700 and is added to the backup paths automatically. Because dumps use
the local sockets, no database port needs to be opened.

### Schedule and retention

The Schedule page sets the systemd calendar spec (default `daily`) and the
randomized delay (default `15m`). Timers are persistent, so a missed run is
attempted after boot.

The Retention page sets:

- keep last, default 0 (disabled)
- keep daily, default 7
- keep weekly, default 4
- keep monthly, default 6
- keep yearly, default 0 (disabled)

Zero disables a rule. Pruning runs as part of the restic backup service
options after the backup.

## Client `/home` backups

The server can run a restic REST endpoint for client devices. The client
backup server is off by default. Settings:

- repository directory, default `/var/lib/ojuny/restic-clients`
- port, default 8000
- open firewall, default on
- append-only mode, default off
- private repositories, default off
- optional htpasswd file

The repository directory may live on a mounted disk or share to offload client
backups. It is added to the server backup excludes so client repositories are
not backed up twice.

The client runs the Ojuny restic patch and points its repository at:

```text
rest:http://<server>:<port>/
```

Add credentials to the repository URL when `htpasswd-file` is configured.
Keep append-only mode off while the client patch runs `restic forget --prune`.
Private repositories require the client repository URL to include the user
name as a subdirectory.

The client restic patch owns `/home`; this page owns server data. Do not add
large media libraries or other caches to server paths; the template already
adds the media root to excludes.

## Secrets

Generated per-service secrets live under `/var/lib/ojuny` with restrictive
permissions:

- Nextcloud: `/var/lib/ojuny/nextcloud/admin.env`; read with
  `ojuny-server password get nextcloud`; change in the Nextcloud UI.
- Pi-hole: `/var/lib/ojuny/pihole/pihole.env`; read with
  `ojuny-pihole-password` or `ojuny-server password get pihole`; rotate with
  `ojuny-pihole-rotate-password` or `ojuny-server password rotate pihole`.
- Restic target passwords: generated files configured per target row.
- Client REST htpasswd: supplied by you through `htpasswdFile`.

`ojuny-server password list` shows the managed service files. `get` reads a
value (using `sudo` when needed); `set` and `rotate` run through `sudo`,
update the file atomically and restart the associated unit where one exists.
`set` and `rotate` refuse Nextcloud.

## Restore

Restore server data into a fresh install with the same flake:

1. Install the system.
2. Restore the flake repository and its lock.
3. Restore the restic repository password file.
4. Restore selected paths with restic, for example:

   ```console
   restic restore latest --target /
   ```

5. Restore database dumps. For PostgreSQL:

   ```console
   sudo -u postgres psql -f /var/lib/ojuny/backup/dumps/postgresql.sql
   ```

   For MariaDB, import `/var/lib/ojuny/backup/dumps/mysql.sql` with the MariaDB
   client as an account with sufficient privileges.
6. Rebuild and reboot with `sudo ojuny rebuild`.

Restoring paths over a running system can overwrite live state; prefer
restoring into a scratch target and copying the files you need. The Nix store
is reproducible from the flake and does not need a backup.

If a target repository is stored on a separate disk or share, mount it before
running restic and ensure the restore location has enough space.

## Limits

- Backups are off by default; enabling the page is required.
- No automatic restore verification or scheduled restore test.
- No default cloud target; you choose the repository path or URL per target.
- Restic passwords are stored on the server as files with mode 0600, not in
  the Nix store, and are not included in the default exclude separately from
  `/var/lib/ojuny`.
- The client REST server is unauthenticated unless you supply an htpasswd file
  or restrict access by firewall and network.
- Append-only mode conflicts with client-side `forget --prune`.
- The backup path includes `/var/lib/ojuny` by default, which contains generated
  secrets; protect the backup repository accordingly.

## Sources

- [Backup documentation](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/docs/backup.md)
- [Backup backend](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/backend/08-backup/01-backup-backend.nix)
- [Backup clients backend](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/backend/08-backup/02-clients-backend.nix)
- [ojuny-server helper](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/09-server/ojuny-server.sh)
