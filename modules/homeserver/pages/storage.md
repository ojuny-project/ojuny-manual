# Storage

> Status: implemented in the repository. NFS, SFTP and share tables default to off.

## What this covers

Data mounts, disk maintenance, NFS and SFTP shares, the shared PostgreSQL and
MariaDB instances, and what storage data is included in server backups.

## Mounts

The Mounts page reuses the `mounts` widget for `fileSystems` entries. It
manages internal data disks and network locations, while core filesystems stay
in the generated hardware module. The generated entries use UUIDs.

The page also controls:

- periodic `fstrim`, on by default
- btrfs scrub, off by default
- SMART monitoring (`smartd`), on by default

`smartd` treats exit status 17 as success so virtual machines without SMART
devices do not fail the unit. The module enables exFAT, F2FS and NTFS support
and installs tools for btrfs, LUKS, DOS/EFI filesystems, ext filesystems,
exFAT, F2FS, NTFS, rsync, SMART and XFS.

There is no RAID or ZFS pool management. Data disks are mounted directly.

## Shares

The Shares page configures NFS exports and SFTP access. Both are off by
default.

### NFS

The NFS section controls:

- enable
- firewall, default on
- clients string, empty allows any client
- share rows with `path`, `group` and `readOnly`

Each share path must be non-empty and have a group. The group is created
automatically and share directories are created with setgid mode `2775`.
Exports use `rw` or `ro`, `sync`, `no_subtree_check` and `root_squash`. Mountd,
statd and lockd use fixed ports 4000, 4001 and 4002. Enabling NFS with the
firewall switch opens TCP and UDP ports 111, 2049, 4000, 4001 and 4002.

### SFTP

The SFTP section controls:

- enable
- chroot root, default `/srv/share`
- share rows with `path`, `group` and `readOnly`

Every SFTP share path must live below the chroot root and have a group. The
share groups are created automatically and directories are created with
mode `2775`, or `2750` for read-only shares. The module enables SSH password
authentication globally and then narrows it with Match blocks:

- members of share groups (excluding `wheel`) from `192.168.0.0/16`,
  `10.44.0.0/24`, loopback and IPv6 loopback get an SFTP-only chrooted session
  with `ForceCommand internal-sftp`, no forwarding, no X11 and no tunnels;
- wheel members keep their normal shell;
- other addresses have password authentication disabled.

`nix-connect` disables password authentication for normal SSH access in its own
backend, but the SFTP backend forces the global setting on to generate PAM
`unixAuth` and then restricts it by Match rule. Treat SFTP as a separate
password-enabled path for share group members on trusted networks.

The repository `docs/storage.md` describes SMB shares and `smbpasswd`. The
current source has no Samba module or SMB option; the Shares page and backend
implement NFS and SFTP only.

## Databases

PostgreSQL and MariaDB are always-running shared instances. The Databases
page manages their database lists and does not start or stop the engines.

- PostgreSQL listens on port 5432 with `max_connections = 200`. Each database
  creates a same-name PostgreSQL user with database ownership. Native services
  use Unix socket peer authentication, so the service account name should match
  the database name.
- MariaDB uses the `mariadb` package on port 3306. Each database creates a
  same-name MariaDB user with all privileges on that database.

Database ports are not opened by the firewall. Native services use the local
socket or loopback. Hydra and Nextcloud use the shared PostgreSQL instance.
Service backends append their database names with `lib.mkAfter`.

## Backup scope

Server backups include `/etc` and `/var/lib/ojuny` by default. The default
exclude list is `/var/lib/ojuny/restic` and `**/.cache`. Media services add
the media library root to excludes and include the media config root. The
client restic repository directory is excluded from server backups.

Database dumps are written to `/var/lib/ojuny/backup/dumps` by default and are
included automatically when database dumps are enabled. See [Backup](backup.md).

## Limits

- No pool creation, snapshots, RAID or ZFS management.
- No SMB support in the current source despite the storage document.
- NFS clients default to everyone when the clients field is empty; set an
  explicit network for a restricted export.
- Share groups are created automatically, but adding the group to user
  accounts is a separate Users page edit.
- Network filesystems depend on the host network and hardware; the template
  does not configure credentials helpers beyond the mount options.

## Sources

- [Storage documentation](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/docs/storage.md)
- [Mounts page](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/04-storage/01-mounts.nix)
- [Shares backend](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/backend/04-storage/02-shares-backend.nix)
- [Databases backend](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/backend/04-storage/03-databases-backend.nix)
- [Backup backend](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/backend/08-backup/01-backup-backend.nix)
