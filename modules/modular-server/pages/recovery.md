# Recovery

> Status: implemented in the repository. Procedural steps are documented; no end-to-end recovery run is recorded.

## What this covers

Recovering the panel, a failed module page, an orphaned page, a removed module
repository input, a previous generation and the flake path. It does not cover
restoring application data because the base has no backup integration.

## Panel recovery

The panel listens on port 8787 by default. If it does not start, inspect the
unit and the build:

```console
systemctl status nix-web-gui
journalctl -u nix-web-gui
```

Confirm the listen address, allowed group of the account and flake path on the
Web panel page. `ojuny.webui.allowedGroups` defaults to `wheel`; a user outside
the allowed groups is rejected by PAM login. `ojuny.webui.flakePath` defaults to
`ojuny.repoPath`.

After correcting the configuration, apply it with `sudo ojuny rebuild` or
`sudo ojuny rebuild boot` when boot mode is needed.

## Failed module page

A page installed under `modules/server/` can fail evaluation after a module
update or a local edit:

1. Disable the service on its page and apply with `sudo ojuny rebuild`.
2. Run `server-modules check` to see the page state.
3. Reinstall a stale page with
   `server-modules reinstall <repo>:<id>`.
4. Remove a page that is no longer wanted with
   `server-modules remove <repo>:<id>`.
5. Apply with `sudo ojuny rebuild`.

If a page source input is missing, evaluation fails with the orphaned page
assertion. Remove the page or restore the input.

Installed pages are imported unconditionally so their options remain declared.
Turning off `ojuny.servermodules.enable` suppresses the manifest and catalogue,
but does not remove or disable installed pages. Disable or remove the page
itself to resolve an evaluation failure caused by its backend.

## Orphaned pages and removing a repository

If a flake input or repository is removed while pages from it remain,
evaluation fails and lists the orphaned file and removal command. Recover in
this order:

1. Remove every installed page from the repository with
   `server-modules remove <repo>:<id>`.
2. Remove the flake input from `flake.nix` or the Flake Inputs page.
3. Run `nix flake lock`.
4. Apply with `sudo ojuny rebuild`.

The CLI refuses to remove a page while its enable assignment is true, while
another installed page depends on it, and for meta-modules. Disable the service
and remove member pages individually. Removals are staged with `git add -u`.

A disabled repository is different from a removed one: its installed pages
remain evaluable, `server-modules check` reports them, and you can re-enable the
repository or remove its pages.

## Rolling back a generation

Every system generation remains available from the boot menu. Boot the
previous generation when a new configuration fails to activate. A running
system also supports rollback through the Ojuny CLI where the subcommand is
available, for example:

```console
sudo ojuny rebuild rollback <generation>
```

After a rollback, run `server-modules check` before installing or updating
modules. Installed pages and the generated manifest belong to the rolled-back
flake; a page written after that generation may not be present in the older
tree and will need to be reinstalled or removed.

Rollback restores system configuration, not user data, module state under
`/var/lib/ojuny`, caches, or files in the flake repository that are not
tracked by Git.

## Repository path and flake discovery

The running system projects the installed flake path to
`/etc/ojuny/flake-path` and sets `OJUNY_REPO_PATH` and `OJUNY_FLAKE`. If tools
cannot find the flake, confirm those values and the `ojuny.repoPath` setting.
`ojuny.repoPath` defaults to `repos/nix-flake` relative to the primary
account's home; an absolute path is also accepted.

The panel's `ojuny.webui.flakePath` overrides the path offered to a signed-in
browser. Confirm it points at the live checkout before editing settings from
the panel.

## Storage and service state

There is no base backup option. Service modules manage their own state
directories under `/var/lib/ojuny`. Rolling back the system does not restore
that state or a database. Use the service's own backup or a separate backup
process if you need to preserve it.

Mounts and shares are present but disabled by default. If a mount unit fails,
check the mount options, device or remote export, and firewall or network path.
Share directories are created by `systemd.tmpfiles`; group membership is a
separate account edit.

## Limits

- No built-in backup or restore for module data.
- No automatic rollback of a failed service; roll back a generation or disable
  the page and rebuild.
- No silent rewrite of pages after priority, policy or backend version changes.
- No factory-reset flow; provisioning a blank machine belongs to the Ojuny ISO
  and `nix-connect`.
- The recovery workflow has not been recorded end to end in the repository.

## Sources

- [Recovery](https://github.com/ojuny-project/ojuny-modular-server/blob/main/docs/recovery.md)
- [Install and first boot](https://github.com/ojuny-project/ojuny-modular-server/blob/main/docs/install.md)
- [Security](https://github.com/ojuny-project/ojuny-modular-server/blob/main/docs/security.md)
- [Module system design](https://github.com/ojuny-project/ojuny-modular-server/blob/main/docs/design/02-module-system.md)
- [Lifecycle design](https://github.com/ojuny-project/ojuny-modular-server/blob/main/docs/design/06-lifecycle-security.md)
