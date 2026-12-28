# Lifecycle operations

> Status: unverified in this manual. The handover and factory-reset scripts, the deprecated remote scripts and the generation commands are described from source. No end-to-end handover, factory reset or remote deployment has a recorded run in the repository documentation.

## What this covers

Machine handover, factory reset, full reset, NixOS generations, first-boot records, configuration commits and the deprecated remote deployment scripts. It does not cover backup strategy or the individual settings pages.

## Machine handover

Machine handover transfers the machine to a new user. The system configuration and hostname are kept. The old user data under `/home` is removed.

```console
$ nix run .#handover -- --dry-run
$ nix run .#handover
```

Run the app from the Ojuny repository, or set `OJUNY_ROOT` to its path. The app accepts `--dry-run` and `--help`.

The script:

1. Resolves the repository root from `OJUNY_ROOT` or the current Git root, finds the host and locates the `users` module or its fallback.
2. Checks that `/home` is a real directory, lists its entries, and warns when the repository is inside `/home`.
3. Requires typing `HANDOVER` before changing anything.
4. Backs up the current users module to `/var/lib/ojuny/handover/<timestamp>/01-user.nix`.
5. Runs the template's `generate-user` helper with `--force` and the existing home state version. This prompts for the new account details.
6. Stages changes in the flake Git repository when `.git` exists.
7. Builds the next boot generation for the host.
8. Clears `/home`, keeping `lost+found`.
9. Offers a reboot.

The new user is created on the next boot and their home is generated. If the repository is inside `/home`, it is removed with the old user; clone it again after the handover.

The script's backup contains the users module, not the old home directories. Copy any data that must survive before running handover.

Manual fallback after regenerating the users module:

```console
$ sudo ojuny rebuild boot
$ sudo find /home -mindepth 1 -maxdepth 1 ! -name lost+found -exec rm -rf -- {} +
$ sudo systemctl reboot
```

`sudo ojuny rebuild boot` makes the new generation the boot default and leaves the running session alone until reboot. Use `sudo ojuny rebuild` instead only when the running system should switch immediately.

## Factory reset

Factory reset returns the template configuration to a fresh copy while keeping the current user, their files, the hostname, the state versions and the hardware configuration.

```console
$ nix run .#factory-reset -- --dry-run
$ nix run .#factory-reset
```

Options:

- `--template URL|PATH` resets from another fork or URL. The default is the repository's `origin` remote.
- `--branch NAME` resets from a named branch. The default is the current branch. An invalid branch name exits 2.
- `--dry-run` prints what will be kept and reset without changing files.
- `--help` prints usage.

Commit and push any template changes you want to keep before resetting. The fresh copy replaces the repository contents. The host-setup documentation describes one fork with one branch per device; `factory-reset --branch` resets from a named branch of the same fork.

The script discovers these files by module name, or uses their fallbacks:

- the `users` module
- the host module
- the configuration module
- the `system-hardware` and `system-bootloader` modules
- the discovered `facter.json`, when present
- the `system-hardware-quirks` module, when present

It also keeps `/home` and all user files, and `.git` is excluded from the replacement, so repository history and remotes stay in place. The script backs up the users, host, hardware, facter and quirks files under `/var/lib/ojuny/factory-reset/<timestamp>/`. The configuration module is preserved in place rather than listed in that backup; the script rewrites `networking.hostName` and `system.stateVersion` back to their previous values after the copy. Review custom configuration before resetting, because the current script preserves the whole configuration module.

The reset flow:

1. Requires typing `RESET`.
2. Clones the template at depth 1, using the selected branch when given.
3. Replaces repository contents with `rsync --delete`, excluding `.git`.
4. Restores the kept files and rewrites hostname and state version.
5. Stages changes with `git add -A` when `.git` exists.
6. Builds the next boot generation for the host.
7. Offers a reboot.

The script's own build step runs a boot-mode build. For a manual boot-mode rebuild on an installed Ojuny system, use `sudo ojuny rebuild boot`.

## Full reset

A full reset is a reinstall through the template setup path. It does not keep the user or their files. Back up anything that must survive first.

Boot the Ojuny ISO and run the template setup path, or use the setup script on an existing NixOS install. The installer routes are the attended ISO, unattended ISO, offline images, minimal installer, setup script and nix-connect. Whole-disk install paths erase the target disk.

The Home Server template does not provide a custom factory-reset or disk-replacement flow. Those belong to the ISO or nix-connect install and recovery routes.

## NixOS generations

NixOS generations are complete bootable systems. They are not incremental snapshots and do not need a snapshot daemon, a recovery flow or a restore step.

- Every retained generation boots at normal speed.
- Any generation can be selected from the bootloader at any time.
- Switching back and forth is supported.
- A failed update or rebuild is recovered by rebooting into the previous generation.
- The previous generation is a normal, usable system with its own users, services and configuration.

The template sets `boot.loader.systemd-boot.configurationLimit = 50`, so the boot menu keeps up to 50 newest generations. Older generations disappear when garbage collected. Keep at least one known good generation when testing a large update.

List generations and roll back:

```console
$ ojuny flake generations
$ sudo ojuny flake rollback
$ sudo ojuny flake rollback 5
$ sudo ojuny rebuild rollback
$ sudo ojuny rebuild rollback 5
```

`sudo ojuny flake rollback` requires root. Without a generation it prompts for the previous generation, the booted generation, or a number of generations back. Pass a generation number to skip the prompt. `sudo ojuny rebuild rollback` delegates to the same rollback path.

Rollback restores system state. It does not restore user files, Flatpak applications, or an imperative password change. A mutable account survives a rollback because it is not part of the generation. The settings GUI password value is a hash in the users module and rolls back with the configuration, because `users.mutableUsers` is `false` by default.

`sudo ojuny rebuild` is the switch action. `sudo ojuny rebuild boot` builds and makes the new generation the boot default without switching the running system. `ojuny rebuild test` builds and tests until the next reboot. The CLI does not reload the desktop session itself; `nix-settings-gui` owns the reload, splash and terminal pause when a rebuild is started from the GUI.

## First boot, commit and reload

The template's first-boot service writes `~/first-boot.log` for the primary normal user with `kernel_start` and `display_manager` timestamps. A Home Manager user service appends `login_ready` after the graphical session target.

After a successful rebuild, commit the configuration so changes and patches stay reviewable:

```console
$ cd ~/repos/nix-flake
$ git status
$ git add -A
$ git commit -m "configure ojuny"
```

If the install used a prepared template or an origin, push the commit to your fork. Without an origin, the repository stays local. If the fork still has the upstream template as `origin`, local commits stay local by design and `git push` is rejected; point `origin` at your own fork to push. A per-device branch keeps machines from sharing changes unintentionally.

The desktop reads generated files from the Nix store and does not reload the shell by itself after activation. Restart the shell with `ojuny dux restart`, or log out and back in. Restarting the compositor closes every window in the session.

## Remote deployment scripts (deprecated)

The template still ships `remote-setup`, `remote-install` and `prepare-remote-repository` scripts and flake apps, but the installer documentation marks all three as deprecated. Use nix-connect for remote deployment and `ojuny-liveimg` for image creation. The old paths are kept for existing setups and are not the supported route.

The deprecated scripts had two behaviors:

- `remote-setup` deploys to a target that already runs NixOS or Ojuny through `deploy-rs`. It accepts `--flake`, `--host`, `--target`, `--ssh-user`, `--remote-build` and `--dry-run`, reads the deploy node from the template flake, and clones a remote flake URL into a temporary directory.
- `remote-install` installs onto a machine that does not run NixOS yet through `nixos-anywhere` with kexec. It prepares a repository with a disko layout when needed, accepts `--target`, `--flake`, `--host`, `--disk`, `--firmware`, `--template`, `--prepare`, `--password`, `--ssh-key`, `--build-on local|remote` and `--dry-run`, and needs SSH access plus enough target memory for the kexec image.
- `prepare-remote-repository` creates a repository with a disko layout and a generic hardware module, with the generated user module from `prepare-repo`. It accepts `--template`, `--root`, `--hostname`, `--username`, `--full-name`, `--disk`, `--firmware`, `--system`, `--state-version`, `--password`, `--hashed-password`, `--ssh-key` and `--force`. It requires a password, hashed password or SSH key so the installed account is not locked.

The generated hardware for a prepared remote machine enables `ojuny.network.deploy-rs.enable`, which installs `deploy-rs`, `disko` and `nixos-anywhere` and opens SSH. It is off by default and is intended only for machines prepared for remote deployment. The scripts have no recorded QEMU runs; use `--dry-run` to inspect the generated command, and check the result with `ojuny flake generations` on the target.

## Limits

- Handover permanently clears `/home` after the boot-mode build succeeds. It backs up the users module only, not home files. Copy home data first.
- A repository stored under `/home` is deleted by handover and must be cloned again.
- Factory reset replaces repository contents and preserves the current configuration module plus hostname and state version. Custom configuration should be reviewed before and after.
- Full reset destroys the target system and user data. It requires the ISO or setup path, or nix-connect.
- Rollback restores system generations only. It does not restore user files, Flatpaks or mutable account state.
- Old generations disappear when garbage collected. Retention is limited by `configurationLimit` and garbage-collection settings.
- The remote deployment scripts are deprecated and untested in this pass. Use nix-connect instead.
- No handover, factory reset or remote deployment has a recorded end-to-end run in the repository documentation.

## Sources

- [Lifecycle design](https://github.com/ojuny-project/ojuny-template/blob/main/docs/07-lifecycle.md)
- [Handover script](https://github.com/ojuny-project/ojuny-template/blob/main/scripts/handover.sh)
- [Factory reset script](https://github.com/ojuny-project/ojuny-template/blob/main/scripts/factory-reset.sh)
- [Remote setup script](https://github.com/ojuny-project/ojuny-template/blob/main/scripts/remote-setup.sh)
- [Remote install script](https://github.com/ojuny-project/ojuny-template/blob/main/scripts/remote-install.sh)
- [Prepare remote repository script](https://github.com/ojuny-project/ojuny-template/blob/main/scripts/prepare-remote-repository.sh)
- [Host setup and safety](https://github.com/ojuny-project/ojuny-template/blob/main/docs/03-host-setup.md)
- [ojuny CLI rebuild and rollback](https://github.com/ojuny-project/ojuny-cli/blob/main/docs/user.md)
- [Remote deployment notes](https://github.com/ojuny-project/ojuny-installer/blob/main/docs/remote-deployment.md)
- [Home Server recovery notes](https://github.com/ojuny-project/ojuny-home-server-template/blob/main/docs/recovery.md)
