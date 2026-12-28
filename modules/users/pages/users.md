# Users and accounts

> Status: implemented in the template. The account generator and user modules are described from the source; no full end-to-end setup run is recorded.

## What this covers

How the template declares accounts and Home Manager homes, what the setup script writes into the users module, how passwords, groups, backups and editor defaults behave, and how `ojuny.primaryUser` is used. It also covers the service accounts and LDAP pages in the home server templates. It does not list every Home Manager or NixOS user option.

## The desktop users module

`modules/01-users/01-user.nix` is the generated account module. It declares `flake.modules.nixos.users`, carries the `@menu` header for **Users** in category `01-Users`, and imports the Home Manager NixOS module. Its configuration holds two blocks in one file:

- `users.users` for the system account, password hash, groups, shell and SSH keys.
- `home-manager.users` for the matching Home Manager home and its `home.stateVersion`.

The checked-in seed defines one normal account named `user` with `uid = 1000`, the groups `networkmanager`, `wheel`, `video`, `input` and `uinput`, the zsh shell, empty SSH authorized keys and a seed password hash. The checked-in file is a template, not personal data.

`scripts/generate-user.sh` fills that module, or the fallback `modules/00-user.nix` when no module declares `users`, and then ensures the module is imported. It refuses to overwrite an existing file unless `--force` is passed; the setup script passes `--force`. The generated file also sets `ojuny.primaryUser` to the chosen account name.

## Settings pages

Two pages own user configuration in the settings menu:

- **Users** (`modules/01-users/01-user.nix`) has one `users` widget labeled `Accounts` with `homeManager = true`. The widget manages `users.users` and the sibling `home-manager.users` block together. Additional accounts can be added from this widget, and the generator adds the account and its Home Manager entry in the same shape.
- **Common settings** (`modules/01-users/02-commonsettings.nix`) sets `home-manager.useGlobalPkgs = true`, `home-manager.useUserPackages = true`, the timestamped backup switch and `users.mutableUsers`.

The editor default is global, not per account. To override it for one account, put `home.sessionVariables.EDITOR = "<editor>";` in that account's **Extra home-manager options** field. It overrides the shared default for that account and survives a rebuild.

### Shared Home Manager behavior

The shared Home Manager module `users-user-editor` provides the editor and MIME defaults for every desktop account:

- `micro` is installed and is the default editor. `EDITOR` is set to `micro` at `mkDefault` priority in the Home Manager session and at normal priority in the system environment so graphical sessions, which do not source the Home Manager session file, see the same value.
- The `ojuny` micro colorscheme is generated from the Stylix palette, and Stylix's built-in micro target is disabled so the generated scheme is the only definition.
- Text and source MIME types default to Dux Edit (`dev.duxlabs.edit.desktop`). An `ojuny-editor` wrapper and desktop entry run the current `$EDITOR`.
- `TERMINAL` defaults to `ghostty`.
- The editor patches `patch-nixvim`, `patch-emacs`, `patch-helix` and `patch-zed` each have a `defaultEditor` switch. Only one may be enabled at a time; the NixOS module has an assertion that fails evaluation when two or more are on.

### Home Manager backups

`ojuny.backup.enable` is on by default on the Common settings page. When it is on, `home-manager.backupCommand` is set to `ojuny-home-manager-backup`. Before Home Manager replaces an existing file, the script removes older backups for that target and moves the current file aside with a timestamp and random suffix. The command takes one file path argument.

Turn the switch off if you do not want timestamped backups next to managed files.

## Account setup prompts

`generate-user` asks for:

- Username, default `user`.
- Description or full name, default `Primary account`.
- Extra groups, default `networkmanager wheel video input`. Add `uinput` if you want the seeded set and need synthetic input through `ydotool`; the prompt default omits it.
- Login shell, default `zsh`.
- Password. An empty answer leaves the account locked with `!`. A non-empty password is hashed with `mkpasswd -m yescrypt`, falling back to `mkpasswd -m sha-512`. The plain text is never written to the flake. If `mkpasswd` is missing, the script stops with an error.
- SSH public keys, repeated until an empty line.

The generated account uses `uid = 1000` and writes `home-manager.users.<name>.home.stateVersion`. The setup script passes the detected or chosen home state version to the generator. `system.stateVersion` is written once by host setup, is not prompted for and is not exposed in the settings menu. Keep both state versions at their original values.

## Passwords and mutable users

`users.mutableUsers` is `false` by default. The password lives in `users.users.<name>.hashedPassword` in the module, so the supported way to change it is the Users page followed by a rebuild. A runtime `passwd` change is not the supported path and does not persist across a generation switch.

Keeping the hash in the flake means account state rolls back with the configuration. If you turn **Mutable users** on, account state becomes imperative: runtime account changes stop rolling back with the generation. The Common settings description states the tradeoff directly.

The template's seed hash and the generator's locked-account option are intentional. A locked account cannot log in with a password until a usable hash is configured.

## Groups

`extraGroups` assigns supplementary groups. The template defaults cover the common desktop needs:

- `networkmanager` allows network control through NetworkManager.
- `wheel` grants administrative access through `sudo`.
- `video` and `input` grant device access; `uinput` is needed for the synthetic input backend used by `ojuny input`.
- `docker` and `libvirtd` are not granted by default. The Docker patch installs and enables the daemon but leaves the user out of `docker`, because that group is root-equivalent; use `sudo docker` or the patch's rootless mode. The Virtualization patch enables `libvirtd` and expects polkit for local sessions instead of group membership. Adding a user to either group is a deliberate host decision.

A group change applies to new sessions. Log out and back in, or reboot, after a rebuild that changes group membership.

## Primary user behavior

`ojuny.primaryUser` is a string option defined by the system configuration backend. Its default is empty, which means detect a primary account. The generated users module sets it to the account name you selected.

When it is set, the backend resolves that entry in `users.users` and uses it for:

- Expanding a relative `ojuny.repoPath` against the primary user's home. `ojuny.repoPath` defaults to `repos/nix-flake` and is projected to `/etc/ojuny/flake-path`.
- The control user passed to `nix-builder-discovery`.
- The initial account passed to `nix-connect`. When `nix-connect` is enabled, an assertion requires `ojuny.primaryUser` to be non-empty.

When the option is empty, the backend prefers the `user` account if it has a home directory, otherwise the first user with a non-null home directory, and falls back to `/home/user` when none exists. Some modules do not read this option and use their own lookup: the networking backend chooses `user` or the first normal user for the default WireGuard watch directory, and the first-boot timing service picks the first normal user by attribute name. Set `ojuny.primaryUser` explicitly when more than one interactive account exists and a module's choice matters.

## Home server variants

The home server templates use a simpler users page and add service and directory accounts:

- **Users** (`modules/01-users/00-user.nix`) defines the primary account `user`, sets `ojuny.primaryUser = "user"` and `users.mutableUsers = false`, uses `bash` by default and ships with a locked password (`!`) and a seed SSH key entry that must be replaced. The home server has no Home Manager block on this page.
- **Service accounts** (`modules/01-users/01-serviceaccts.nix`) exposes a `table-attrset` keyed by account name. Each entry creates a group and a system user with `isSystemUser = true`, the `nologin` shell, `createHome = false`, the optional description, and a home of `/var/lib/<name>` unless the row sets one.
- **LDAP** (`modules/01-users/03-ldap.nix`) is a hidden page backed by a loopback OpenLDAP bridge. It listens on `127.0.0.1:3893` with base DN `dc=ojuny,dc=lan` and state directory `/var/lib/ojuny/ldap`, and adds the primary user to `ldap-clients`. Every normal account with a usable password hash becomes an LDAP person entry that reuses the Linux password hash in `{CRYPT}` form. Accounts with an empty, null, `!` or `*` password are skipped, and a warning is printed when no usable account exists. Group membership is exposed as POSIX groups and an `ojunyMemberOf` attribute; `wheel` members map to the admin groups.

The removed Authelia identity pages are inert stubs in the home server templates. The loopback LDAP bridge replaces them.

## Verify

Inspect the generated module and the declared accounts:

```sh
sed -n '1,120p' ~/repos/nix-flake/modules/01-users/01-user.nix
ojuny flake option users.users
ojuny flake option ojuny.primaryUser
```

Expected: the module has one normal account with the chosen name, groups, shell and password hash, and `ojuny.primaryUser` names that account. The home server templates use the paths listed above when present, with `modules/00-user.nix` as the fallback.

## Limits

- `users.mutableUsers` is off by default, so runtime account changes are outside the supported workflow. Enabling it makes account state imperative and removes generation rollback for accounts.
- No end-to-end install and first login is recorded for these templates. The generator's refusal to overwrite, hash handling and account shape are described from the scripts.
- The editor default cannot be set per account in the settings widget; use the Extra home-manager options override or a dedicated host module.
- `ojuny.primaryUser` is not consulted by every module; networking and first-boot timing use their own fallback account selection.
- In the home server templates, the LDAP directory includes only normal accounts with a usable password hash. Locked accounts are omitted until they have a password, and the LDAP page is hidden in the settings menu.
- The checked-in desktop seed and the generator prompt defaults differ on `uinput`: the seed includes it, the prompt default does not.

## Sources

- [Desktop users module](https://github.com/ojuny-project/ojuny-template/blob/main/modules/01-users/01-user.nix)
- [Desktop common settings](https://github.com/ojuny-project/ojuny-template/blob/main/modules/01-users/02-commonsettings.nix)
- [Shared editor backend](https://github.com/ojuny-project/ojuny-template/blob/main/modules/backend/01-users/03-user-editor.nix)
- [generate-user script](https://github.com/ojuny-project/ojuny-template/blob/main/scripts/generate-user.sh)
- [Host setup specification](https://github.com/ojuny-project/ojuny-template/blob/main/docs/03-host-setup.md)
- [Settings menu and users page](https://github.com/ojuny-project/ojuny-template/blob/main/docs/02-settings-menu.md)
- [System configuration backend and primary user](https://github.com/ojuny-project/ojuny-template/blob/main/modules/backend/01-system/01-configuration-backend.nix)
- [Flake module contract](https://github.com/ojuny-project/ojuny-template/blob/main/docs/12-flake-module-contract.md)
- [Home server users module](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/01-users/00-user.nix)
- [Home server service accounts](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/01-users/01-serviceaccts.nix)
- [Home server LDAP backend](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/modules/backend/01-users/03-ldap-backend.nix)
