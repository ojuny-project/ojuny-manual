# nix-connect install

> Status: implemented. The daemon, CLI with TUI, GTK4 client, install, deploy, update, pairing, multi-key selection, key rotation and re-deploy, revocation, key sharing, publish and deploytarget ISO are present. The local control socket is restricted by group membership; per-UID authorization and the service-user split remain open. No per-user package installation is performed by the flow.

## What this covers

The nix-connect installation route: using the deploy target ISO, booting and preparing a live target, running a remote install, choosing a branch, using a second drive for `/home`, enabling LUKS2 root or home encryption, updating installed devices, publish, verification and install failures. It does not cover the local Calamares or minimal ISO installers. Components, NixOS module options, discovery and identity, pairing and the key model, the consent gate, the security model and the CLI reference are on the `nix-connect` page in the `nix-connect` module.

## Boot and pair a target

A live target for nix-connect boots the deploytarget ISO. It runs the nix-connect daemon, advertises itself on the LAN, accepts the selected management key and exposes its block devices for the install flow. Deploy-target ISO build commands, image contents and the image security boundary are on the `nix-connect` page in the `nix-connect` module.

Boot the ISO on the target and connect it to the same LAN; on Wi-Fi, run `nmtui` from the console. Pair the live target from the administration device before installing, following the pairing flow on the `nix-connect` page in the `nix-connect` module. During a deploy the live target switches to tty2 and opens a full-screen monitor showing phase, a progress bar, elapsed time and result; Escape returns to the tty1 console. The monitor uses Ojuny marks only when the deployed flake is an Ojuny template.

## Remote install

Use `nixconnect deploy` against a discovered live target to install a flake:

```sh
nixconnect deploy <device> --flake URL --host <host> --branch <device-branch>
```

`--branch` defaults to `main` on `register` and `deploy`. The flake must be a git URL, not a local path, and a public repository; nix-connect does not manage, store or inspect git credentials. The administration device runs git as the invoking user with that user's environment and needs push access when the Ojuny preparation path commits and pushes. Local paths are not a deploy source.

The GTK wizard and TUI deploy form offer the same fields as the CLI. They ask for disk, firmware, hostname, account, password or SSH keys, locale, keymap, timezone, swap, root encryption and passphrase, and the optional second-drive `/home` settings. The summary shows the encryption mode without exposing passphrases. Every mutating command is subject to the consent gate described on the `nix-connect` page in the `nix-connect` module.

### Install flow

1. The administrator selects a live device and a flake URL, branch and host.
2. The administrator answers the install prompts. If the selected flake does not include the nix-connect daemon, the UI warns before the destructive phase that the device will not be manageable after install.
3. The administration daemon clones the flake URL and branch into a job directory, creates a git backup ref at the pre-edit HEAD, prepares it if needed, and builds the system closure.
4. The daemon copies the closure to the target over one SSH connection, then stages the device identity, management keys, authorized-keys file, registration, job record and prepared tree.
5. The target acknowledges handoff and takes ownership of the job.
6. The target runs `disko`, partitions and mounts the target, runs the preparation applications, and runs `nixos-install` locally as root. No SSH session is held during this phase. The installed configuration keeps the git history, and the target receives the prepared tree in the home directory at the Ojuny repository path so local rebuilds and the settings GUI work.
7. The target reboots. The installed daemon reads the carried state, verifies the active system generation against the staged closure and marks the job succeeded or failed.
8. The registration is written as part of handoff, so it is already present when the new system boots.

The administration device is required for preparation and handoff only. After handoff it can be shut down.

The target disk is selected from block devices reported by the live target. Selection applies the shared target-disk filters on the `Install routes overview` page and additionally rejects disks that contain an existing vfat partition. An explicit device bypasses the filters. Firmware defaults to automatic detection from `/sys/firmware/efi`, with an explicit override.

### Ojuny template preparation

For an Ojuny install, the Ojuny preparation path wins when the flake exposes the preparation package and template modules; otherwise install uses the generic ephemeral wrapper.

An Ojuny template has no disko by design, so the prepared hardware module is required for install and later updates. The preparation flow:

1. Clone the registered URL and branch into a job directory and create a git backup ref.
2. Partition and mount the target root disk. When a second-drive `/home` mode is selected, prepare and mount the home disk or partition first under the shared home rules on the `Install routes overview` page.
3. Run the template's preparation with the prompt values. The template's `prepare-repo` and `regenerate-hardware` applications are used when present; see the `Flake module contract` page in the `core` module. It writes the target hardware and disko module, bootloader, user module with the administrator's public key, host imports, and `ojuny.network.deploy-rs.enable = true`.
4. In commit mode, stage only the files the preparation touched, commit with the user's git identity, and push the current branch. Deploy from the pushed revision.
5. In no-commit mode, keep the preparation changes uncommitted in the local tree and deploy from the prepared local tree. The registration records `installMode = no-commit` and `updatesAllowed = false`.
6. After install, unmount the home mount and close the home LUKS mapper. The target's local checkout matches what was installed.

No-commit is install-only and intended for testing, repositories that must not be modified, and pre-installed devices linked to an owner's remote later.

A generic flake uses an ephemeral wrapper that supplies disko, bootloader and a deploy-rs activation configuration. The wrapper is never pushed, does not generate a user module and does not set `users.users.<account>`. It pins its own `deploy-rs` and `disko` inputs. A generic flake that wants to stay managed should include the nix-connect NixOS module and enable it; the management keys are carried into the new root, and the flake's sshd configuration must include `adminAuthorizedKeyFile` through the module or a later rebuild can remove the authorized keys.

## Home disk modes and LUKS

A live Ojuny install can use a second drive as `/home`:

```sh
nixconnect deploy <device> --flake URL --host <host> \
    --home-mode reformat --home-disk /dev/sdb --home-filesystem ext4

nixconnect deploy <device> --flake URL --host <host> \
    --home-mode reformat --home-disk /dev/sdb --home-filesystem btrfs \
    --home-encrypt --home-passphrase 'secret'

nixconnect deploy <device> --flake URL --host <host> \
    --home-mode existing --home-partition /dev/sdb1
```

`--home-mode` accepts `none`, `reformat` and `existing`; empty means `none`. The other home flags are `--home-disk DISK` for `reformat`, `--home-partition PARTITION` for `existing`, `--home-filesystem ext4|btrfs|xfs|f2fs` for `reformat`, and `--home-encrypt` with `--home-passphrase PASSPHRASE` for an encrypted reformat or an existing LUKS partition. The shared home drive and LUKS rules are on the `Install routes overview` page.

Both modes follow the shared home-drive refusal filters, and home disk choices exclude the currently selected root disk, including a manually entered root device path. The GTK wizard shows the home controls on a separate Home drive page after Disk format and hides controls that do not apply; the TUI skips the same irrelevant rows.

Root encryption is enabled with `--encrypt` and `--disk-passphrase`.

## Branch selection

One fork can serve several devices by keeping one branch per device in the same repository. The registration stores the branch and every later update uses it.

```sh
nixconnect branches --flake URL

nixconnect register <device> --flake URL --branch <device-branch> --host <host>
nixconnect deploy <device> --flake URL --branch <device-branch> --host <host>
nixconnect publish --remote URL --branch <device-branch>
```

On `publish`, an empty `--branch` keeps the registered branch, falling back to `main`. `nixconnect branches --flake URL` prints the remote branch names one per line.

The GTK deploy wizard shows remote branch names below the branch field. The field stays editable, so a branch that is not listed can still be typed. The list refreshes when the flake URL changes, and a failed listing only leaves the list empty; the wizard keeps working with the typed branch. The list is advisory and does not change the flag behavior or the install flow.

The branch is part of the registration and of every deploy and publish request.

## Deploy and update installed devices

On an installed device, `nixconnect update <device>` updates from the registered flake and branch:

1. Select update and a confirmation mode, automatic or manual, or accept the module default.
2. The target applies the consent gate.
3. The target fetches the latest commit on the registered branch and evaluates `nixosConfigurations.<host>`.
4. The target captures the previous system path, builds the new system and starts the `deploy-rs` activation in a transient systemd unit.
5. With magic rollback on, the unit runs with rollback and auto-rollback, the job's confirm timeout and a job-scoped canary path. After the switch, the job waits for confirmation.
6. Automatic mode has a manager verify the new control plane and an SSH login as the configured account, then confirm. Manual mode shows both checks and enables confirm only after both pass; any accepted manager key can confirm.
7. Removing the canary completes activation and the job verifies the new generation. If the canary is not removed before the deadline, the activation rolls back to the previous generation and the job fails.

Magic rollback defaults and module options are on the `nix-connect` page in the `nix-connect` module; the UI can override them per job. Magic rollback is automatically disabled when the new configuration does not include the daemon, because there is no new daemon to accept confirmation.

`nixconnect deploy` on an installed device with a different flake replaces the system configuration while keeping user files and the disk layout. It warns when a registration exists and differs, requires explicit confirmation if the selected flake does not include the daemon, and moves the registration to the new flake with `installMode = pushed` only when the new configuration includes the daemon. A destructive reinstall is out of scope for deploy; see Limits.

## Publish

Publish is the supported way to link a no-commit device to its owner's remote. It runs locally on the device as the invoking user using normal git authentication:

```sh
nixconnect publish --remote URL --branch <device-branch>
```

Publish verifies the registration is in no-commit mode, commits uncommitted preparation changes with the invoking user's git identity, asks you to create an empty repository on a git host with no README, license or initial commit, verifies with `git ls-remote` that the repository has no refs, adds the URL as a remote, pushes the current branch, sets upstream, verifies the remote ref equals the local commit, and updates the registration to the new URL and branch with `installMode = pushed` and `updatesAllowed = true`. The existing upstream remote is kept for diffs. Any failure leaves the registration unchanged. The consent gate applies because the registration changes. Publish never force-pushes, rewrites history or resolves conflicts automatically.

## Verify

Check the job list and job detail on the administration device:

```sh
nixconnect jobs
nixconnect job <job>
nixconnect devices
nixconnect info <device>
```

On an Ojuny target after install, the prepared flake is at the installed flake location from `ojuny.repoPath` (default `/home/<user>/repos/nix-flake`; see the `Flake module contract` page in the `core` module), with the installed commit and settings configuration in place. Check that the job succeeded, the registration and branch are present, the daemon reappears, and the generated hardware module contains the disko layout and `/home` when a home drive was selected. Apply later changes with `sudo ojuny rebuild boot` for the next boot or `sudo ojuny rebuild` to switch immediately; see the `Build and rebuild` page in the `cli` module.

The design lists unit, VM and CI tests covering identity, pairing, key sharing, jobs, Ojuny install with home modes, no-commit and publish, update and magic rollback, and the deploytarget ISO. The README states the flows are implemented; it does not include a verified hardware installation transcript.

## If it fails

Discovery, pairing, key-sharing and consent-gate failures are on the `nix-connect` page in the `nix-connect` module.

| Condition | Result |
| --- | --- |
| Push rejected | Warning; optional no-commit install after confirmation, updates disabled |
| Remote branch lacks the host | Update and deploy stop before building |
| Build fails | Job fails, target untouched |
| Activation fails before confirmation, confirmation timeout, or SSH health check fails | Activation rolls back, job fails, registration unchanged |
| No administration device during confirmation | Activation rolls back |
| Reboot during confirmation | Job interrupted; next boot may use the new generation |
| Copy fails before handoff | Job fails, target untouched |
| Install fails before disko | Target untouched; retry is safe |
| Install fails during disko | Target disk partially written; physical access required |
| Target reboots mid-install | Job record is lost with the live environment; device does not appear |
| New system fails to boot | Device does not return; job stays unresolved |
| Identity mismatch after boot | Daemon refuses to adopt carried state and reports it |
| Deployed flake lacks the daemon | Device leaves the network after activation; magic rollback disabled with warning |
| No-commit registration | Updates disabled until publish or verified re-registration |
| Secure Boot enabled | Deploytarget ISO does not boot |
| Wi-Fi without `nmtui` | Device does not appear |
| Administration device powers off before handoff | Job is lost before install starts |

If reactivating the previous generation also fails, the rollback wrapper sets the previous generation as the boot generation and reboots. Physical access is required if that also fails.

## Limits

- No kexec; a destructive reinstall requires booting the deploytarget ISO.
- The Ojuny install path needs the template's `prepare-repo` and `regenerate-hardware` applications and template modules; the generic path is not shaped to an arbitrary Ojuny template and does not generate a user module. Omni-compatibility rules are on the `Flake module contract` page in the `core` module.
- LUKS2 is supported for the root disk and the optional home drive under the shared rules on the `Install routes overview` page. The encryption passphrase transits to the target because the target runs `disko`; a compromised target during install sees it, though it is never persisted to a file, the store or a log, and logs are redacted before persistence.
- The deployment monitor, branch list and wizard fields show the same API data as the CLI.

Tool scope, deploy-target ISO build and security boundary, local socket security, key handling, pairing and module-option limits are on the `nix-connect` page in the `nix-connect` module.

## Sources

- [nix-connect README](https://github.com/ojuny-project/nix-connect#readme)
- [nix-connect design](https://github.com/ojuny-project/nix-connect/blob/main/docs/design.md)
- [nix-connect implementation plan](https://github.com/ojuny-project/nix-connect/blob/main/docs/implementation-plan.md)
- [ojuny-template flake module contract](https://github.com/ojuny-project/ojuny-template/blob/main/docs/12-flake-module-contract.md)
- [ojuny-installer remote deployment note](https://github.com/ojuny-project/ojuny-installer/blob/main/docs/remote-deployment.md)
- [ojuny-cli rebuild reference](https://github.com/ojuny-project/ojuny-cli/blob/main/docs/cli-reference.md)
