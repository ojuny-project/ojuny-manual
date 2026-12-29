# Recovery

> Status: implemented in the repository. Procedural steps are documented; no end-to-end recovery run is recorded.

## What this covers

Recovering the panel, a failed module page, an orphaned page, a removed module
repository input and a previous generation. It does not cover restoring
application data; base omissions are on [Modular server](overview.md).

## Panel recovery

Panel startup diagnostics, options and login are on `nix-web-gui` in
`nix-web-gui`; template panel defaults are on [Modular server](overview.md).
Apply corrected configuration as described in `Build and rebuild` in `cli`.

## Failed module page

A page installed under `modules/server/` can fail evaluation after a module
update or a local edit. Disable the service on its page, apply the change as
described in `Build and rebuild` in `cli`, then use the check, reinstall and
remove commands on [Server modules](modules.md).

If a page source input is missing, evaluation fails with the orphaned-page
assertion; remove the page or restore the input. The unconditional-import rule
and the effect of disabling `ojuny.servermodules.enable` are on
[Server modules](modules.md).

## Orphaned pages and removing a repository

The orphaned-page assertion and the removal order for a repository input are on
[Server modules](modules.md). A disabled repository keeps its installed pages
evaluable and is reported by `server-modules check`; a removed repository input
requires removing its pages first.

## Rolling back a generation

Generic generation rollback is on `Lifecycle operations` in `lifecycle`;
rollback commands and modes are on `Build and rebuild` in `cli`. After a
rollback, run `server-modules check` before installing or updating modules.
Installed pages and the generated manifest belong to the rolled-back flake; a
page written after that generation may not be present in the older tree and
needs reinstall or removal.

Rollback restores system configuration, not module state under
`/var/lib/ojuny`, caches or files in the flake repository not tracked by Git.

## Storage and service state

Service modules manage their own state under `/var/lib/ojuny`. Rolling back the
system does not restore that state or a database; use the service's own backup
or a separate backup process. Base backup omissions are on
[Modular server](overview.md).

Mounts and shares, share directory creation and group membership are on
[Modular server](overview.md); generic mount behavior and failure checks are on
`Storage and mounts` in `storage`, and account membership is on
`Users and accounts` in `users`.

## Limits

- No automatic rollback of a failed service; roll back a generation or disable
  the page and apply the change as described in `Build and rebuild` in `cli`.
- No factory-reset flow; provisioning a blank machine belongs to the Ojuny ISO
  and `nix-connect`; generic reset routes are on `Lifecycle operations` in
  `lifecycle`.
- The recovery workflow has not been recorded end to end in the repository.

Module system limits are on [Server modules](modules.md); base omissions are on
[Modular server](overview.md).

## Sources

- [Recovery](https://github.com/ojuny-project/ojuny-modular-server/blob/main/docs/recovery.md)
- [Install and first boot](https://github.com/ojuny-project/ojuny-modular-server/blob/main/docs/install.md)
- [Security](https://github.com/ojuny-project/ojuny-modular-server/blob/main/docs/security.md)
- [Module system design](https://github.com/ojuny-project/ojuny-modular-server/blob/main/docs/design/02-module-system.md)
- [Lifecycle design](https://github.com/ojuny-project/ojuny-modular-server/blob/main/docs/design/06-lifecycle-security.md)
