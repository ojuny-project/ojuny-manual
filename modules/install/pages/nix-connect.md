# nix-connect install

> Status: implemented. The daemon, CLI with TUI, GTK4 client, install, deploy, update, pairing, multi-key selection, key rotation and re-deploy, revocation, key sharing, publish and deploytarget ISO are present. The local control socket is restricted by group membership; per-UID authorization and the service-user split remain open. No per-user package installation is performed by the flow.

## What this covers

Remote installation and management with nix-connect: running the daemon and clients without adding packages to a per-user environment, booting a deploytarget ISO, pairing a live target, running an install or deploy, choosing a branch, using a second drive for `/home`, enabling LUKS2 root or home encryption, updating installed devices and verifying the result. It also covers publish, no-commit mode, failures and limits. It does not cover the local Calamares or minimal ISO installers, which are separate routes.

## Components and installation

nix-connect is a LAN management utility for NixOS devices. It has three components:

- `nixconnect-daemon`: discovery, identity, pairing, registration and jobs.
- `nixconnect`: the CLI, with TUI when run with no arguments. The alias `ncon` points at the same binary.
- `nixconnect-gui`: the GTK4 client.

The frontends are clients of the local daemon and require it at runtime. A server may install only the daemon; an administration laptop installs the daemon plus one or both frontends. There is no daemon-less mode.

No per-user package installation is needed to try or run the CLI. Run it with `nix run`, or declare packages in the system configuration. Releases also publish self-extracting bundles `nixconnect.bin`, `nixconnect-daemon.bin` and `nixconnect-gui.bin` with `SHA256SUMS`, and a release flake tarball that installs the pinned assets without compiling.

```sh
# Run the CLI without adding it to the system
nix run github:ojuny-project/nix-connect#nixconnect

# Example release flake input for a system configuration
{
  inputs.nix-connect-bin.url =
    "tarball+https://github.com/ojuny-project/nix-connect/releases/download/v0.1.0/nix-connect-flake.tar.gz";
}
```

Use the release flake packages in `environment.systemPackages` when a runtime should install the pinned asset. The release flake does not replace the source flake for the NixOS module, the deploytarget ISO or a development build. There is no per-user package installation step: the daemon and frontends either run through `nix run` or are declared as system packages.

### NixOS module

```nix
{
  inputs.nix-connect.url = "github:ojuny-project/nix-connect";

  outputs = inputs@{ nixpkgs, ... }: {
    nixosConfigurations.host = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        inputs.nix-connect.nixosModules.default
        {
          services.nix-connect = {
            enable = true;
            discovery.auto = true;
          };
        }
      ];
    };
  };
}
```

The module creates the service, state and runtime directories under `/var/lib/nix-connect` and `/run/nix-connect`, the `nix-connect` group, the local PAM service, and the firewall entries. The local control socket is `/run/nix-connect/control.sock` with group `nix-connect` and mode 0660.

Discovery and control use two TCP ports per mesh, default 5060 for signed public info and 5061 for the HTTPS control plane. Both are configurable with `services.nix-connect.infoPort` and `services.nix-connect.controlPort`. Firewall rules open them only to private, link-local and unique-local prefixes, and a public-IP gate disables discovery on networks the user has not explicitly trusted.

If the module is evaluated with `services.nix-web-gui` present, it reads `services.nix-web-gui.enable` and `services.nix-web-gui.port` (default disabled and 8787) and passes them to the daemon. The GTK client shows an `Open nix-web-gui` button for a selected device that advertises the service.

## Deploy target ISO

A live target for nix-connect boots the deploytarget ISO. It runs the nix-connect daemon, advertises itself on the LAN, accepts the selected management key and exposes its block devices for the install flow.

Build the generic image directly:

```sh
nix build .#nixosConfigurations.deploytarget.config.system.build.isoImage
```

Or build one from the management daemon with the selected management public key and a template source:

```sh
nixconnect build-iso
nixconnect build-iso --source URL --output PATH
```

The runtime form embeds the selected management public key. It builds from a git flake template URL stored on the device, defaulting to `github:ojuny-project/nix-connect` and exposing `nixosConfigurations.deploytarget`. The source can be changed from the GUI, the TUI, or `build-iso --source URL` without rebuilding the daemon. The daemon writes a wrapper flake that extends that target with the current selected key and builds the ISO as a Nix out-link. The template revision is independent of the daemon revision.

The default out-link is `deploy-target-iso` in the current directory; `--output PATH` or `-o PATH` overrides it, and `~` in the path expands to the caller's home directory. The out-link points to the Nix result directory, so the image is at `deploy-target-iso/iso/deploytarget-<short-id>.iso`. The daemon does not copy the image; the out-link and directories belong to the invoking user.

The image has no desktop, no installer and no Calamares. It boots to a console, connects wired networking with DHCP, auto-logs in on tty1 with a message explaining that `nmtui` connects Wi-Fi, and starts the daemon. On Wi-Fi, run `nmtui` from the console. The image enables NetworkManager for that purpose. It has passwordless sudo for the live account so the consent gate permits installs, provides `disko` and `nixos-install` for the target-side install, reports block devices, uses hostname `deploy-target`, enables flakes for the daemon's builds, and generates its identity at boot rather than baking one into the image. The module options `adminAuthorizedKey` and `adminAuthorizedKeyFile` seed and share the management public key.

The deploytarget ISO is unsigned and requires Secure Boot to be disabled at boot. Physical boot plus a UEFI setup password is the documented physical access boundary.

## Pair and discover a target

Boot the live target on the same LAN. It appears in the administration device's discovery list. Pair it once to add it to the target list:

```sh
nixconnect devices
nixconnect pair start <device>
nixconnect pair pending
nixconnect pair confirm <device> <code>
```

Pairing stores the device identity and allows the manager key to manage it. A target accepts manager public keys and grants nothing back. The consent gate still applies to each mutation: a target without `NOPASSWD` sudo requires proof of a local account, and a wrong account, absent wheel account or password lockout is refused. A target with passwordless sudo, such as the live deploytarget ISO, reduces the gate to pairing.

When a deploy starts, the live target switches to tty2 and opens a full-screen monitor showing phase, a progress bar, elapsed time and result. Escape returns to the tty1 console. The monitor uses Ojuny marks only when the deployed flake is an Ojuny template; another flake gets a neutral "System deployment" title.

## Remote install

Use `nixconnect deploy` against a discovered live target to install a flake:

```sh
nixconnect deploy <device> --flake URL --host <host> --branch <device-branch>
```

`--branch` defaults to `main` on `register` and `deploy`. The flake must be a git URL, not a local path, and a public repository; nix-connect does not manage, store or inspect git credentials. The administration device runs git as the invoking user with that user's environment and needs push access when the Ojuny preparation path commits and pushes. Local paths are not a deploy source.

The GTK wizard and TUI deploy form offer the same fields as the CLI. They ask for disk, firmware, hostname, account, password or SSH keys, locale, keymap, timezone, swap, root encryption and passphrase, and the optional second-drive `/home` settings. The summary shows the encryption mode without exposing passphrases. Every mutating command requires the consent gate; a non-interactive form requires `--yes` where a confirmation would otherwise appear.

### Install flow

1. The administrator selects a live device and a flake URL, branch and host.
2. The administrator answers the install prompts. If the selected flake does not include the nix-connect daemon, the UI warns before the destructive phase that the device will not be manageable after install.
3. The administration daemon clones the flake URL and branch into a job directory, creates a git backup ref at the pre-edit HEAD, prepares it if needed, and builds the system closure.
4. The daemon copies the closure to the target over one SSH connection, then stages the device identity, management keys, authorized-keys file, registration, job record and prepared tree.
5. The target acknowledges handoff and takes ownership of the job.
6. The target runs `disko`, partitions and mounts the target, runs the preparation applications, and runs `nixos-install` locally as root. No SSH session is held during this phase. The installed configuration keeps the git history, and the target receives the prepared tree in the home directory at the Ojuny repository path so local rebuilds and the settings GUI work.
7. The target reboots. The installed daemon reads the carried state, verifies the active system generation against the staged closure and marks the job succeeded or failed.
8. The registration is written as part of handoff, so it is already present when the new system boots.

The administration device is required for preparation and handoff only. After handoff it can be shut down. A failure before handoff leaves the target untouched and the job on the administration device. The root encryption passphrase exists only in memory on the administration device and target during install; it is sent over mTLS, used by `disko`, and never written to a file, the store or a log. Logs are redacted before persistence.

The target disk is selected from block devices reported by the live target. The default filters reject removable or USB disks, read-only disks, disks smaller than 8 GiB, the live medium, mounted disks or disks with mounted partitions, and disks that contain an existing vfat partition. An explicit device bypasses the filters. Firmware defaults to automatic detection from `/sys/firmware/efi`, with an explicit override.

### Ojuny template preparation

For an Ojuny install, the Ojuny preparation path wins when the flake exposes the preparation package and template modules; otherwise install uses the generic ephemeral wrapper.

An Ojuny template has no disko by design, so the prepared hardware module is required for install and later updates. The preparation flow:

1. Clone the registered URL and branch into a job directory and create a git backup ref.
2. Partition and mount the target root disk. When a second-drive `/home` mode is selected, prepare and mount the home disk or partition first.
3. Run the template's preparation with the prompt values. The template's `prepare-repo` and `regenerate-hardware` applications are used when present; nix-connect recognizes an Ojuny template only when both are present. It writes the target hardware and disko module, bootloader, user module with the administrator's public key, host imports, and `ojuny.network.deploy-rs.enable = true`. A mounted `/home` is recorded as `fileSystems."/home"` by the hardware generator.
4. In commit mode, stage only the files the preparation touched, commit with the user's git identity, and push the current branch. Deploy from the pushed revision.
5. In no-commit mode, keep the preparation changes uncommitted in the local tree and deploy from the prepared local tree. The registration records `installMode = no-commit` and `updatesAllowed = false`.
6. After install, unmount the home mount and close the home LUKS mapper. The target's local checkout matches what was installed.

A push failure in commit mode produces the same no-commit result only after a second confirmation; the administrator can continue with a non-updatable device or abort. No-commit is install-only and intended for testing, repositories that must not be modified, and pre-installed devices linked to an owner's remote later. Updates are disabled until `publish` or an explicit verified re-registration.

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

`--home-mode` accepts `none`, `reformat` and `existing`; empty means `none`. The other home flags are `--home-disk DISK` for `reformat`, `--home-partition PARTITION` for `existing`, `--home-filesystem ext4|btrfs|xfs|f2fs` for `reformat`, and `--home-encrypt` with `--home-passphrase PASSPHRASE` for an encrypted reformat or an existing LUKS partition.

- `none` keeps `/home` on the root filesystem and hides the home controls.
- `reformat` requires a whole disk, creates one GPT partition and formats it as ext4, btrfs, xfs or f2fs. With `--home-encrypt` the partition is wrapped in LUKS2 and the filesystem is created on the mapped device.
- `existing` mounts an ext4, btrfs, xfs or f2fs partition without formatting it, or opens an existing `crypto_LUKS` partition and mounts its inner filesystem.

Both modes reject the target disk, the live medium, mounted devices, removable and USB media, the ESP and unsupported filesystems. The home disk choices exclude the currently selected root disk, including a manually entered root device path. The GTK wizard shows the home controls on a separate Home drive page after Disk format and hides controls that do not apply; the TUI skips the same irrelevant rows. The summary shows the encryption mode without exposing passphrases.

### LUKS rules

Root encryption is enabled with `--encrypt` and `--disk-passphrase`. The passphrase is sent in memory to the target, used by `disko` and never persisted.

- For `reformat`, enable `--home-encrypt` and provide `--home-passphrase`, unless root encryption is enabled; then the root passphrase is reused and no separate home passphrase is required.
- For `existing`, a plain supported partition mounts directly. A `crypto_LUKS` partition is opened as `crypthome` with `--home-passphrase` when provided, or with the root passphrase when `--home-passphrase` is omitted or empty and root encryption is enabled.
- If both passphrases are set and differ, the home passphrase opens the existing LUKS partition and the root passphrase is added as an additional key using a temporary mode-0600 key file that is deleted immediately.
- The boot passphrase is prompted by initrd at boot; no persistent keyfile is written and no home key file is placed on the ESP.

The home device is mounted before `regenerate-hardware`, so the generated hardware module contains `fileSystems."/home"`. The primary user's directory is normalized to mode `0700` and ownership `1000:100`. The home mount is unmounted and the LUKS mapper is closed after the install.

## Branch selection

One fork can serve several devices by keeping one branch per device in the same repository. The registration stores the branch and every later update uses it.

```sh
nixconnect branches --flake URL

nixconnect register <device> --flake URL --branch <device-branch> --host <host>
nixconnect deploy <device> --flake URL --branch <device-branch> --host <host>
nixconnect publish --remote URL --branch <device-branch>
```

`--branch` defaults to `main` on `register` and `deploy`. On `publish`, an empty `--branch` keeps the registered branch, falling back to `main`. `nixconnect branches --flake URL` prints the remote branch names one per line.

The GTK deploy wizard shows remote branch names below the branch field. The field stays editable, so a branch that is not listed can still be typed. The list refreshes when the flake URL changes, and a failed listing only leaves the list empty; the wizard keeps working with the typed branch. The list is advisory and does not change the flag behavior or the install flow. Remote self-registration on a device with `services.nix-connect.registration.branch = ""` resolves the checked-out branch of the local repository at runtime; set an explicit branch to pin it.

The branch is part of the registration and of every deploy and publish request. If the remote branch lacks the selected host, update and deploy stop before building.

## Deploy and update installed devices

On an installed device, `nixconnect update <device>` updates from the registered flake and branch:

1. Select update and a confirmation mode, automatic or manual, or accept the module default.
2. The target applies the consent gate.
3. The target fetches the latest commit on the registered branch, evaluates `nixosConfigurations.<host>` and stops if the host is absent.
4. The target captures the previous system path, builds the new system and starts the `deploy-rs` activation in a transient systemd unit.
5. With magic rollback on, the unit runs with rollback and auto-rollback, the job's confirm timeout and a job-scoped canary path. After the switch, the job waits for confirmation.
6. Automatic mode has a manager verify the new control plane and an SSH login as the configured account, then confirm. Manual mode shows both checks and enables confirm only after both pass; any accepted manager key can confirm.
7. Removing the canary completes activation and the job verifies the new generation. If the canary is not removed before the deadline, the activation rolls back to the previous generation and the job fails.

Magic rollback is enabled by default. Automatic mode uses a short timeout, 60 seconds by default; manual mode uses a much longer timeout, 10 minutes by default. The module sets defaults and the UI can override them per job. Magic rollback is automatically disabled when the new configuration does not include the daemon, because there is no new daemon to accept confirmation. A reboot during the confirmation window ends the canary and the next boot may use the new generation.

`nixconnect deploy` on an installed device with a different flake replaces the system configuration while keeping user files and the disk layout. It warns when a registration exists and differs, requires explicit confirmation if the selected flake does not include the daemon, and moves the registration to the new flake with `installMode = pushed` only when the new configuration includes the daemon. There is no kexec and no disk wipe; a destructive reinstall requires booting the deploytarget ISO.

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

On an Ojuny target after install, the prepared flake is at the repository path from `/etc/ojuny/flake-path` (default `/home/<user>/repos/nix-flake`), with the installed commit and settings configuration in place. Check that the job succeeded, the registration and branch are present, the daemon reappears, and the generated hardware module contains the disko layout and `/home` when a home drive was selected. Apply later changes with `sudo ojuny rebuild boot` for the next boot or `sudo ojuny rebuild` to switch immediately; the installed flake is the local source for those rebuilds.

The design lists unit, VM and CI tests covering identity, pairing, key sharing, jobs, Ojuny install with home modes, no-commit and publish, update and magic rollback, and the deploytarget ISO. The README states the flows are implemented; it does not include a verified hardware installation transcript.

## If it fails

| Condition | Result |
| --- | --- |
| No daemon on the administration device | Frontends refuse to start and name the missing service |
| No peers discovered | Empty list; discovery continues |
| Pairing not confirmed | Nothing is stored; the request expires |
| Key sharing not confirmed | No key is transferred |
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
| Wrong account, no wheel account and no NOPASSWD, or password lockout | Consent gate refuses the mutation |
| Deployed flake lacks the daemon | Device leaves the network after activation; magic rollback disabled with warning |
| No-commit registration | Updates disabled until publish or verified re-registration |
| Secure Boot enabled | Deploytarget ISO does not boot |
| Wi-Fi without `nmtui` | Device does not appear |
| Administration device powers off before handoff | Job is lost before install starts |

A failed install during or after `disko` requires physical access and a fresh boot of the deploytarget ISO. A failed activation with magic rollback on returns to the previous generation; if reactivating the previous generation also fails, the rollback wrapper sets the previous generation as the boot generation and reboots. Physical access is required if that also fails.

## Limits

- nix-connect is LAN-only and aims at NixOS devices on a local network. It is not fleet management, policy, users or groups, public WAN management, or a cloud service. Windows and macOS targets are out of scope.
- The deploytarget ISO is `x86_64-linux` only, unsigned and not Secure Boot signed. Secure Boot must be disabled to boot it. Physical boot plus a UEFI setup password is the physical access boundary.
- Deploy sources are git URLs and branches, public repositories only. nix-connect does not handle git credentials, private repositories or GitHub authentication.
- The Ojuny install path needs the template's `prepare-repo` and `regenerate-hardware` applications and template modules; the generic path is not shaped to an arbitrary Ojuny template and does not generate a user module. Omni-compatibility is not guaranteed.
- No kexec and no destructive reinstall of an installed device; reinstall by booting the deploytarget ISO. Deploying a flake that lacks the daemon removes the device from the network.
- No-commit installs have updates disabled until publish or re-registration. Publish never force-pushes, rewrites history or resolves conflicts. A push failure in commit mode needs a second confirmation.
- Magic rollback is on by default and is disabled when the new configuration lacks the daemon. A reboot during the confirmation window bypasses magic rollback. A second rollback failure requires physical access.
- LUKS2 is supported for the root disk and the optional home drive. The boot passphrase is prompted by initrd, no persistent home keyfile is written, and an existing LUKS home with a different passphrase gets the root passphrase added as an extra key using a temporary mode-0600 file. The encryption passphrase transits to the target because the target runs `disko`; a compromised target during install sees it, though it is never persisted.
- Home drive mode is one whole disk or one existing partition, with ext4, btrfs, xfs or f2fs; no home RAID or multi-device btrfs. The filters reject the target disk, live medium, mounted devices, removable and USB media, ESP and unsupported filesystems.
- The local control socket is restricted by group membership; per-UID authorization and the service-user split are open. The consent gate decides per device; passwordless sudo reduces it to pairing. Handover is not implemented. The GTK and TUI clients require the local daemon.
- The deployment monitor, branch list and wizard fields show the same API data as the CLI, but no verified hardware transcript is recorded in the repository.

## Sources

- [nix-connect README](https://github.com/ojuny-project/nix-connect#readme)
- [nix-connect design](https://github.com/ojuny-project/nix-connect/blob/main/docs/design.md)
- [nix-connect implementation plan](https://github.com/ojuny-project/nix-connect/blob/main/docs/implementation-plan.md)
- [ojuny-template flake module contract](https://github.com/ojuny-project/ojuny-template/blob/main/docs/12-flake-module-contract.md)
- [ojuny-installer remote deployment note](https://github.com/ojuny-project/ojuny-installer/blob/main/docs/remote-deployment.md)
- [ojuny-cli rebuild reference](https://github.com/ojuny-project/ojuny-cli/blob/main/docs/cli-reference.md)
