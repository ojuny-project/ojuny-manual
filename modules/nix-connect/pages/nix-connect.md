# nix-connect

> Status: implemented, with open hardening work. Applies to nix-connect 0.1.0. The daemon, CLI/TUI, GTK4 client, pairing, key sharing, deploy and update flows, and deploy target ISO are implemented. Local per-UID authorization, the service-user split, and running git as the calling user remain open.

## What this covers

How nix-connect discovers NixOS devices on a LAN, pairs with them one way, manages administration keys, installs or updates a flake on a target, chooses a branch and optional second `/home` drive, and builds a deploy target ISO. It also covers the NixOS module options, the `nix-web-gui` advertisement, security boundaries, and binding limits.

## Enable through the Ojuny template

Enable `nix-connect` in the Ojuny template configuration and set at least `services.nix-connect.enable = true;`. Rebuild with:

```sh
sudo ojuny rebuild
```

An example module configuration:

```nix
services.nix-connect = {
  enable = true;
  discovery.auto = true;
  initialAccount = "nixos";
};
```

The module creates the systemd service, the `nix-connect` group, the state and runtime directories, the local PAM service, the polkit policy for the panic action, and the OpenSSH authorized-keys integration. It enables OpenSSH and adds the managed key file to `services.openssh.authorizedKeysFiles`. The daemon runs as root; the `nix-connect` group owns local socket access.

The module provides three packages: `nixconnect-daemon`, `nixconnect` (CLI and TUI, also installed as `ncon`), and `nixconnect-gui` (GTK4 client). The CLI is installed by default and the GUI is not. For temporary execution from the source flake:

```sh
nix run github:ojuny-project/nix-connect#nixconnect
```

The frontends are clients of the daemon and need it running. There is no daemon-less mode.

## Components

- `nixconnect-daemon`: owns device identity, management keys, discovery, trust, registration, jobs, the ssh-agent socket, and the deploy target ISO build.
- `nixconnect`: CLI. With no arguments it opens the bubbletea TUI. The `ncon` symlink points to the same binary.
- `nixconnect-gui`: GTK4 client over the same local control API.

The GUI polls the dashboard every two seconds, rebuilds only when rendered data changes, and supports multi-select with Ctrl+click. Actions are grouped as Manage, Connect, and System. Jobs, trust, keys, and the ISO builder use dedicated dialogs. Every mutating command requires the consent gate, with `--yes` on non-interactive CLI forms where applicable.

## Planes and ports

| Plane | Default | Transport | Authentication | Contents |
| --- | --- | --- | --- | --- |
| Public info | TCP 5060 | Plain HTTP | None, signed payload | Hostname, addresses, SSH port, device kind, pairing flag, capabilities, nix-web-gui flag and port, version, job summary |
| Remote control | TCP 5061 | HTTPS | Pinned device certificate for transport, management key signature for authority | Device details, registration, actions, jobs, events, pairing, key sharing |
| Local control | Unix socket | HTTP over Unix socket | Socket group membership | Same API plus local-only actions |

The local socket defaults to `/run/nix-connect/control.sock` (mode 0660, group `nix-connect`). The daemon also serves the held management keys through an ssh-agent socket at `/run/nix-connect/agent.sock`.

The remote API is HTTPS with client certificates required. The certificate pins the caller identity for transport and pairing, but authorization comes from a timestamped, nonce-bearing signature by a management key accepted by the target. Requests without a valid signature are rejected before dispatch. Timestamps outside a two-minute window and replayed nonces are rejected. `GET /v1/status`, `GET /v1/devices`, `POST /v1/pair/start`, and `POST /v1/keys/share/claim` are reachable without a management signature.

## Discovery and identity

Each device generates an Ed25519 identity keypair on first start under `services.nix-connect.stateDir`. The fingerprint is the SHA-256 of the raw public key, base32 without padding; the short ID is the first eight characters. A self-signed TLS certificate is generated from the same key.

Discovery scans configured CIDR ranges or the connected subnet, with a probe interval, per-probe timeout, worker count, self-exclusion, and a signed public info payload at `GET /.nix-connect/v1/info`. The signature proves possession of the advertised key and binds fields to that key; it does not prove the hostname. Discovery is advisory: a discovered device is never added to the managed target list automatically. The manager's local target records are the only authority.

The registry records the last known address per fingerprint and prunes entries older than the discovery TTL. The daemon derives the TTL from the interval and timeouts with a two-minute minimum. The design also specifies a public-IP gate; see Limits for the current module wiring.

## Pairing and management keys

Pairing is one-way from manager to target:

1. The manager contacts the target with its selected management public key.
2. The target rejects a management key it already owns and stores a pending request for the manager identity.
3. The target operator confirms locally in the CLI/TUI/GUI trust view.
4. The manager confirms with the short code shown by both sides. The target records the manager key, and the manager records the target identity in its target list.

When the target already accepts the presented key, as on a target booted from a deploy target ISO built for that manager, no pending request is created and the manager records the target in one action.

A device may hold several management keys under `<stateDir>/management/`, mode 0400. One is selected for pairing and ISO builds, but a device manages every target that accepted any key it holds. Management does not depend on selection. Accepted manager keys on a target live in `admin_authorized_keys`; the daemon rewrites that file on pairing, re-deploy, and panic, and sshd reads the same file.

Useful CLI commands:

```sh
nixconnect status
nixconnect devices
nixconnect info <device>
nixconnect ssh <device>
nixconnect pair start <device>
nixconnect pair pending
nixconnect pair confirm <device> <code>
nixconnect key list
nixconnect key select <fingerprint>
nixconnect key rotate
nixconnect key redeploy <device>...
nixconnect key share
nixconnect key receive <device> <secret>
nixconnect managers [remove <fingerprint>]
nixconnect targets [remove <device>]
nixconnect panic
```

A device is addressed by hostname, short ID, or fingerprint.

Key operations:

- `key rotate` creates a new management key, selects it, and keeps the old keys. Rotation alone revokes nothing; remove the old key from targets with `key redeploy`.
- `key redeploy <device>...` installs the selected public key and removes every other manager key on each target, keeping the target's own keys. It runs non-interactively in list order and reports per device.
- `key share` starts a local push share and prints a single-use secret and comparison code. The secret expires after five minutes. `key receive` imports the sealed key without changing local selection. The private key is sealed to an ephemeral X25519 key using HKDF with the secret.
- `panic` removes every accepted manager key from this device while keeping the device's own keys. It requires polkit and cannot be triggered remotely. A system without a running polkit daemon fails closed.

Removing a manager key rewrites the authorized-keys file, so it removes SSH access as well. Removing a target record only stops listing that device; the target keeps its keys until re-deploy or panic.

## Consent gate

Mutations reproduce sudo's authorization decision on the target. The target first tests whether the configured account has NOPASSWD sudo through `/run/wrappers/bin/sudo`. If not, the frontend prompts for a username and password, the target checks wheel membership, and PAM authenticates through the dedicated service (`services.nix-connect.pamService`, default `nixconnect`). Failures are rate-limited by the daemon and PAM. The password is sent over mTLS, used once, zeroed, and never logged or persisted.

The gate applies to deploy, update, register, unregister, and publish. A device with no wheel account and no passwordless sudo cannot be mutated remotely. The ISO live account has passwordless sudo, so a live install needs no password.

## Live install, installed updates, and deploy-rs

`nixconnect deploy <device> --flake <url> ...` has two paths:

- **Live target.** The administration daemon clones and prepares the flake, builds the closure, copies it over SSH, and stages identity, management keys, authorized keys, config, registration, and job state into the target. The target acknowledges handoff and then runs disko and `nixos-install` locally as root, followed by a reboot. This follows the nixos-anywhere phase sequence (closure copy, disko partitioning, nixos-install, verification) without running the nixos-anywhere orchestrator, so the target owns the job and the administrator may disconnect after handoff. The system returns with the same identity, registration, and management keys; no re-pairing is needed. If the flake exposes `prepare-remote-repository`, the target clones and prepares the Ojuny template; otherwise the flake is deployed as-is.
- **Installed target.** `deploy` to a different flake or `update` uses deploy-rs. The target evaluates `nixosConfigurations.<host>`, builds the system and activation, and starts the deploy-rs activation in a transient systemd unit with magic rollback and auto-rollback. There is no kexec and no disk wipe. The registration moves to the new flake only after successful activation. A configuration that omits the daemon leaves the device off the network; the UI warns before activation.

Magic rollback is enabled by default in automatic mode (60 second timeout) and can be set to manual (600 second timeout). The manager polls the target's control plane and opens a one-shot SSH check as the configured account. When both pass, automatic mode confirms; manual mode shows the results and countdown. On timeout, the activation rolls back to the previous generation. If reactivating the previous generation fails, the wrapper sets it as the boot generation, runs the bootloader update, and reboots. A reboot during the window ends the canary.

Ojuny preparation commits and pushes to the registered branch when the administrator has push access. A no-commit deploy records `installMode = no-commit` and disables updates until `publish` links a new empty remote, pushes, and updates the registration.

## Second-drive /home and LUKS

For a live install, the deploy request accepts an optional second-drive `/home`:

```sh
nixconnect deploy <device> --flake URL --host <host> \
  --home-mode reformat --home-disk /dev/sdb --home-filesystem ext4
nixconnect deploy <device> --flake URL --host <host> \
  --home-mode reformat --home-disk /dev/sdb --home-filesystem btrfs \
  --home-encrypt --home-passphrase 'secret'
nixconnect deploy <device> --flake URL --host <host> \
  --home-mode existing --home-partition /dev/sdb1
```

`--home-mode` accepts `none`, `reformat`, and `existing`:

- `reformat` requires a whole disk, wipes it with `sgdisk --zap-all`, creates one GPT Linux partition, and formats it as ext4, btrfs, xfs, or f2fs. It optionally encrypts with LUKS2 via `--home-encrypt` and `--home-passphrase`. When root encryption is enabled with `--encrypt` and `--disk-passphrase`, an encrypted home reformat reuses the root passphrase and needs no separate home passphrase.
- `existing` mounts an existing ext4, btrfs, xfs, or f2fs partition without formatting, or opens an existing `crypto_LUKS` partition as `crypthome`, detects the inner filesystem, and mounts it. A plain partition needs no passphrase. An existing LUKS partition uses `--home-passphrase` when supplied, or the root passphrase when home passphrase is omitted and root encryption is enabled. If both passphrases are set and differ, the home passphrase opens the container and the root passphrase is added as an extra key through a temporary mode-0600 key file deleted immediately.

Both modes reject the target disk, live medium, mounted devices, removable or USB media, the ESP, and unsupported filesystems. vfat and NTFS are not accepted for `/home` because they cannot carry POSIX ownership. The home device is mounted before `regenerate-hardware`, so the generated hardware module records `fileSystems."/home"`. After install the primary user's directory is normalized to mode 0700 and ownership 1000:100; then the home mount is unmounted and the LUKS mapper is closed. No persistent keyfile is written; initrd prompts for the boot passphrase.

The GTK wizard places home controls on a separate Home drive page after Disk format and hides fields that do not apply. The TUI deploy form skips hidden rows and both exclude the selected root disk, including a manually typed path. The summary shows the encryption state without exposing passphrases.

## Branch selection

One fork can serve several devices, one branch per device. The registration stores the branch and later updates use it.

```sh
nixconnect branches --flake URL
nixconnect register <device> --flake URL --branch <device-branch> --host <host>
nixconnect deploy <device> --flake URL --branch <device-branch> --host <host>
nixconnect publish --remote URL --branch <device-branch>
```

`--branch` defaults to `main` on `register` and `deploy`. On `publish`, an empty branch keeps the registered branch, falling back to `main`. The GTK deploy wizard lists remote branch names below the editable branch field. The list is advisory; a branch not listed can still be typed. `services.nix-connect.registration.branch = ""` marks self-registration as automatic and resolves the checked-out branch of a local repository at runtime; set an explicit branch to pin it. A failed resolution falls back to `main`.

## Deploy target ISO

`nixconnect build-iso` runs an ISO build as a daemon job:

```sh
nixconnect build-iso
nixconnect build-iso --source URL --output /path/deploy-target-iso
```

The daemon writes a wrapper flake that imports the configured ISO template URL (default `github:ojuny-project/nix-connect`) and extends `nixosConfigurations.deploytarget` with the selected management public key, then builds the image as a Nix out-link. `--output` or `-o` overrides the default `deploy-target-iso` in the caller's current directory; `~` expands to the caller's home. The image is at `<out-link>/iso/deploytarget-<short-id>.iso`. The daemon does not copy the image. The source URL is stored on the device and can also be changed from the GUI and TUI. The template flake must expose `nixosConfigurations.deploytarget`.

The live image boots to a console, connects wired networking with DHCP, starts the daemon, enables SSH for the embedded management key, includes NetworkManager for `nmtui` on Wi-Fi, has passwordless sudo for the live account, and provides disko and `nixos-install`. The device identity is generated at boot, never baked into the image. During a deploy the live target switches to tty2 and shows phase, progress, elapsed time, and result; Escape returns to the tty1 console. Ojuny branding appears only when the deployed flake is an Ojuny template. The image is unsigned and requires Secure Boot to be disabled; physical boot plus a UEFI setup password is the security boundary. The ISO carries no private material and is not proof of provenance.

The module options `adminAuthorizedKey` and `adminAuthorizedKeyFile` seed the management public key for the daemon and sshd.

## nix-web-gui integration

When `services.nix-web-gui` is present during evaluation, the module reads its `enable` and `port` (falling back to disabled and 8787) and passes them to the daemon. The daemon signs `web-gui` and `web-gui-port` into the public info payload, so discovery carries them to managers. The GTK client shows an **Open nix-web-gui** button in the selected-device status panel when the target advertises it, opening `http://<targetip>:<targetport>` through `xdg-open` with `gio open` as fallback. IPv6 addresses are bracketed.

## Module options

| Option | Default | Meaning |
| --- | --- | --- |
| `enable` | `false` | Enable the daemon, group, OpenSSH integration, PAM service, and polkit policy |
| `kind` | `installed` | Device kind advertised on the public plane: `installed` or `live` |
| `package`, `cliPackage`, `guiPackage` | packages from this flake | Binary sources |
| `cli.enable` | `true` | Install the CLI/TUI package |
| `gui.enable` | `false` | Install the GTK4 package |
| `infoPort` | `5060` | Public info port |
| `controlPort` | `5061` | Remote HTTPS control port |
| `socket` | `/run/nix-connect/control.sock` | Local control socket |
| `agentSocket` | `/run/nix-connect/agent.sock` | ssh-agent socket for management keys |
| `stateDir` | `/var/lib/nix-connect` | Identity, keys, config, trust, jobs, registration |
| `initialAccount` | `nixos` | Default SSH and consent account |
| `members` | `[ initialAccount ]` | Accounts added to the `nix-connect` group |
| `sshUser`, `sshPort` | `initialAccount`, `22` | Advertised SSH defaults |
| `pamService` | `nixconnect` | PAM service created for the consent gate |
| `discovery.auto` | `true` | Scan the connected subnet |
| `discovery.ranges` | `[]` | Explicit CIDR ranges |
| `discovery.interval` | `60` | Seconds between scans |
| `discovery.timeout` | `2` | Probe timeout in seconds |
| `discovery.workers` | `64` | Concurrent probes |
| `trustedNetworks` | `[]` | Declared public-network allowlist option |
| `publicIpUrl` | `""` | Declared public IP lookup option |
| `magicRollback.enable` | `true` | Use deploy-rs magic rollback by default |
| `magicRollback.mode` | `automatic` | `automatic` or `manual` |
| `magicRollback.automaticTimeout` | `60` | Automatic confirmation window in seconds |
| `magicRollback.manualTimeout` | `600` | Manual confirmation window in seconds |
| `openFirewall` | `true` | Allow info, control, and SSH TCP ports in the NixOS firewall |
| `adminAuthorizedKey` | `""` | Seed management public key on first start |
| `adminAuthorizedKeyFile` | `${stateDir}/admin_authorized_keys` | File sshd reads and the daemon rewrites |
| `registration.repository` | `""` | Repository for self-registration |
| `registration.branch` | `""` | Branch for self-registration; empty resolves the checked-out branch for local paths |
| `registration.host` | `""` | Host attribute for self-registration |

When `openFirewall` is true, the module adds `infoPort`, `controlPort`, and `sshPort` to `networking.firewall.allowedTCPPorts`, which opens them without source prefix filtering. The `trustedNetworks` and `publicIpUrl` options are declared but the module does not pass them to the daemon, and the daemon has no corresponding command-line flags; the public-IP gate is not active through the current module.

## Limits

- A management key is shared by every holder. Removing a holder requires deleting the key there and re-deploying the selected key to affected targets. Rotation alone does not revoke.
- The local daemon runs as root and treats every local socket caller as `local`. Group membership is the current boundary; per-UID authorization and the service-user split are open. Git also runs as the daemon user rather than the calling user; repositories must be public.
- The `trustedNetworks` and `publicIpUrl` module options are not wired to the daemon start command. Discovery has no active public-IP gate through the module.
- Pairing a target needs local approval unless it already accepts the presented key, as an ISO target does.
- There is no kexec and no destructive reinstall of an installed device. To wipe it, boot the deploy target ISO.
- Private repositories are unsupported. Deployed flakes are public git URLs. nix-connect does not manage git credentials or conflict resolution.
- Handover is out of scope.
- A no-commit device is not updatable until published or re-registered.
- A deployed generic configuration without the daemon leaves the network and cannot be updated.
- A target reboot during a live install loses the live job record; the job never claims success.
- The encryption passphrase transits to the target during install and is visible to a compromised target during install. No persistent keyfile is written.
- An existing `/home` with multiple top-level user directories and no match for the installed user stops with a named error instead of guessing.
- Magic rollback needs a manager reachable for the confirmation window and requires SSH and the configured account to remain reachable. A reboot during the window ends the rollback guard. If rollback reactivation fails, the boot generation is set to the previous generation and the device reboots; a second failure needs physical access.
- A device with no wheel account and no passwordless sudo cannot be mutated remotely.
- The public info plane reveals hostnames, addresses, and SSH ports by design. The info payload is signed but not private.
- A key share is single use and expires in five minutes; the recipient must compare the code to detect a substituting relay.
- Revoking all management privileges removes the generated authorized-keys lines, but a static management key compiled into the configuration returns on the next rebuild. Keep management keys out of the target configuration.
- An older `trust.json` from the earlier mutual-trust model is renamed to `trust.v1.json` and not migrated. Devices must be paired again.
- Fingerprints can contain `/`; control routes require URL-escaped fingerprints.
- The deploy target ISO is x86_64-linux only, unsigned, and needs Secure Boot disabled. Wi-Fi on a target needs `nmtui`.
- `key redeploy` reports per device; an offline or failed target keeps its old keys.
- The ISO is built per selected management key. A new key needs a new image for new targets.
- The remote console and local control socket are the daemon's runtime; the module opens firewall ports globally when `openFirewall` is true.

## Security model

Management is one-way. A target accepts manager public keys and grants nothing back. Possessing a target identity key or being listed as a managed device authorizes nothing. Every remote control request needs a valid management key signature; device certificates pin transport identity and pairing. Self-management with the target's own key is rejected.

Management private keys never appear on a command line, in an environment variable, or in the Nix store. They are exposed only through the daemon's local ssh-agent socket. The local control and agent sockets are protected by the `nix-connect` group, which is the current trust boundary pending per-UID authorization.

The ISO's physical boot is the consent for seeding its manager key. It is not proof of provenance: a copied image becomes a managed endpoint at most and is not added to a target list until the manager pairs with it.

## Sources

- [nix-connect repository](https://github.com/ojuny-project/nix-connect)
- Repository documents: `README.md`, `docs/design.md`, `docs/implementation-plan.md`
- Source: `nix/module.nix`, `cmd/`, `internal/`
