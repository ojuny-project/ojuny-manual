# Troubleshooting

> Status: pending and unverified. No entry below has a recorded run in this manual. Each entry is taken from the repository documentation and checked against the source where the source is available. Entries for unfinished or untested paths are labelled.

Entries are grouped by stage. Each gives cause, fix and the point where the problem stops being local. Owning pages and tool modules carry the full procedures and limits.

## Install

### `experimental Nix feature 'nix-command' is disabled`

Cause: flakes and `nix-command` are off in the Nix configuration.

Fix: enable both and start a new shell. The `Nix settings` page in the `core` module covers the defaults.

Stop if the setting is active and flake commands still fail.

### The installer cannot fetch inputs

Cause: an online image lacks a route to its inputs, or an offline image needs a custom path absent from its store.

Fix: use a wired connection, an offline image for the default system, or add a cache. The `Offline and discovery images` page in the `install` module covers offline coverage and discovery fallback.

Stop if an offline install reports a missing store path.

### Custom clone or Git setup stops the install

Cause: a bad template URL, branch, token, missing preparation application or failed origin setup.

Fix: reopen the installer from `Install Ojuny`, correct the template or origin details and retry. The `Attended ISO install` page in the `install` module covers installer failures and credential handling.

Stop if valid details still fail.

## Boot

### The display is broken in QEMU

Cause: plain VGA, QXL and 2D `virtio-vga` render the Wayland session incorrectly.

Fix: use a GL-enabled virtio GPU display and matching firmware. The `Attended ISO install` page in the `install` module has the QEMU flags.

Stop if `gl=on` still gives a corrupted session.

### Secure Boot left the system unbootable

Cause: Secure Boot is a manual UEFI flow with no automatic rollback; a wrong key, firmware change or cleared keys can remove the boot path. Enrollment can also trigger a BitLocker recovery prompt.

Fix: confirm the BitLocker recovery key first, then use `Repair Secure Boot keys` in Setup Mode or restore firmware settings and re-enroll. The `Secure Boot` page in the `secure-boot` module covers the boundary, board steps, `dbx` and consequences.

Stop if firmware has no Setup Mode or enrollment repeatedly fails.

### `Ojuny Recovery` is missing or the recovery UKI is not built

Cause: the switch may be off, the machine may not be UEFI with a mounted ESP, the service may have failed, or the image is not built yet.

Fix: check `ojuny.recovery.enable` and `ojuny recovery status`, run `sudo ojuny recovery rebuild`, and inspect the service journal. The `Recovery` page in the `recovery` module covers build inputs and signing.

Stop if the manifest is written but the firmware entry is missing; check `ojuny bootorder status` or the firmware menu. The UKI does not survive a corrupted ojuny ESP.

### The boot order changes after a Windows update

Cause: Windows can reset the firmware boot order.

Fix: boot Ojuny once from the firmware menu, or run `sudo ojuny bootorder fix`. The `Recovery` page in the `recovery` module owns the boot-order rule and repair commands.

Stop if the service runs but the top two entries stay wrong; check EFI firmware, `efibootmgr` and partition metadata.

### `Other systems` is missing or lists nothing

Cause: the optional helper is off, a new drive has not been scanned, the scan sees only internal non-USB EFI loaders, or an unsigned helper is refused under Secure Boot.

Fix: enable `ojuny.multiboot.enable` and run `sudo ojuny multiboot rescan`. The `Multiboot` page in the `multiboot` module covers scan timing, signing and limits.

Stop if the internal ESP is visible, the helper is signed and the target still does not appear. A Linux loader not on an ESP is outside its reach.

## Rebuild

### A build is killed with `signal: killed`

Cause: the build ran out of memory; parallel jobs multiply peak memory.

Fix: lower **Max build jobs** and **Cores per job** on the `Nix settings` page in the `core` module, or use `ojuny flake build --serial`. That page covers derived limits and cgroup behavior.

Stop if the build dies with one job while the cgroup limit is still hit; inspect `journalctl -u nix-daemon`.

### A rebuild fails after an update

Cause: an updated input changed a module, package or option the host uses.

Fix: reboot into the previous generation, validate and build with a serial check, then revert the commit or pin the changed input. The `Updates and rollback` page in the `updates` module and the `Build and rebuild` page in the `cli` module cover rollback and rebuild modes.

Stop if validation fails with the input pinned and no local edits.

### `ojuny rebuild` reports no configuration for the hostname

Cause: `ojuny rebuild` refuses a resolved host that does not match the machine hostname unless `OJUNY_HOST` was set.

Fix: pass `--host <name>` or set `OJUNY_HOST=<name>`. The `ojuny CLI` page in the `cli` module covers discovery.

Stop if the host is configured and the same error repeats.

## Desktop

### The display layout is wrong

Cause: the generated default monitor rules do not match the monitor.

Fix: set values on the Display page using the reported outputs, switching to a TTY if the screen is unreadable. The `Windows and workspaces` page in the `ojuny-desktop` module covers monitor rules and outputs.

Stop if the settings do not apply after reconnecting the monitor; include `ojuny display list` output.

### The theme does not change after rebuild

Cause: the theme is generated into the store, and the running shell and compositor read configuration at startup instead of reloading.

Fix: restart the shell and compositor as described on the `Configuration` page in the `ojuny-desktop` module.

Stop if `~/.config/dms` points at the new store path and the shell still shows the old palette; check `ojuny dux status`.

## Updates

### The update GUI does not update packages

Cause: `simple-nix-update-gui` is a repository-sync checker, not a package updater, and it and the DMS updater are off by default. `nix-monitor` is a separate Dux plugin.

Fix: update the intended input, validate and rebuild as on the `Updates and rollback` page in the `updates` module. The `Simple Nix Update GUI` page in the `simple-nix-update-gui` module and the `Components and troubleshooting` page in the `ojuny-desktop` module cover the tools.

Stop if the update succeeds and the rebuild fails.

### A rollback did not restore everything

Cause: rollback restores system generations only.

Fix: restore user data from backup, roll back Flatpaks separately, and manage the password in configuration. The `Lifecycle operations` page in the `lifecycle` module owns rollback scope.

Stop if the system generation itself is not restored.

## Patches

### A patch is installed but nothing changed

Cause: install copies and stages a module and enables nothing; the patch or global switch may be off, a hand-copied module may be unstaged, or no rebuild has run.

Fix: check `ojuny-patches list installed` and `ojuny-patches info <id>`, enable the patch and **Enable patches**, stage hand-copied modules or use the settings GUI Sync button, then rebuild. The `Patches` page in the `patches` module owns the patch lifecycle.

Stop if the module is staged and both switches are on with no effect.

### `ojuny-patches install` exits 5 or 6

Cause: exit 5 is a validation failure and exit 6 is a conflict.

Fix: run `ojuny-patches sync`, `list available` and `info <id>`, then install a missing dependency first or use an exact ID. The `Patches` page in the `patches` module and the `Commands` page in the `cli` module cover exit codes and patterns.

Stop if the dependency is installed and the command still exits 5 or 6.

### Removing a patch breaks evaluation

Cause: removing a module while its enable switch is on leaves an option set without a declaration.

Fix: turn the patch switch off and rebuild, remove it with `ojuny-patches remove <id>`, then rebuild again. The `Patches` page in the `patches` module owns the safe order.

Stop if the switch is off and the module is removed but evaluation still fails on that option.

## Tools

### `ojuny settings` opens a window instead of showing a page

Cause: `ojuny settings` opens `nix-settings-gui`, a persistent configuration editor; most other commands change runtime state only.

Fix: use `ojuny settings [page]` or `ojuny raw-settings <page>` and rebuild. The `Settings menu` page in the `settings-menu` module and the `Commands` page in the `cli` module cover both paths.

Stop if a control does not show; the `Menu and option annotations` page in the `settings-menu` module covers module shape rules.

### Session commands fail with missing `dms` or no graphical session

Cause: `dms` and `mmsg` come from the running Mango and Dux session, not `ojuny-cli`, so they are not on the login or SSH `PATH`. Lock commands need an active graphical session.

Fix: run session commands from the graphical session and check `ojuny doctor` for backend availability. The `ojuny CLI` page in the `cli` module covers session and service behavior.

Stop if `dms` and `mmsg` are on `PATH` inside the session and the command still fails.

### A CLI command is missing or fails with a usage error

Cause: the installed command surface is incomplete, or an older guide names a command the installed binary does not expose.

Fix: check `ojuny --help` or `man ojuny` and run `ojuny doctor`. The `Commands` page in the `cli` module owns the command surface, and the `ojuny CLI` page covers shared behavior.

Stop if the man page lists the command and the backend is present but it still fails.

### The CLI or agent resolves the wrong flake or host

Cause: flake and host resolution use environment, config and fallbacks; mutating agent commands reject `--flake` and use the configured Ojuny flake.

Fix: pass `--flake` and `--host` for read-only checks, or set `OJUNY_FLAKE` and the settings GUI flake path as documented. The `ojuny CLI` page in the `cli` module owns resolution order; the `Agentic Ojuny` page in the `agent` module covers agent command behavior.

Stop if the resolved path and host are correct and the command still fails.

### A settings control does not appear

Cause: the module does not match the annotation, option-tree or scanner support rules.

Fix: follow the module shape rules on the `Menu and option annotations` page in the `settings-menu` module; the `Patches` page in the `patches` module covers patch shape.

Stop if the control still does not render with the documented shape.

## Limits

Third-party patches and agents are Nix code evaluated with the privileges of the system configuration; the `Patches` page in the `patches` module and the `Agentic Ojuny` page in the `agent` module cover their security boundaries. Disk failure, firmware bugs and unsupported hardware are out of scope. No entry above has a recorded run in this manual.

## Sources

- [Installer README and QEMU instructions](https://github.com/ojuny-project/ojuny-installer#readme)
- [Installer attended install notes](https://github.com/ojuny-project/ojuny-installer/blob/main/docs/attended-install.md)
- [Secure Boot flow](https://github.com/ojuny-project/ojuny-template/blob/main/docs/06-secure-boot.md)
- [Multiboot design](https://github.com/ojuny-project/ojuny-template/blob/main/docs/09-multiboot.md)
- [Recovery design](https://github.com/ojuny-project/ojuny-template/blob/main/docs/10-recovery.md)
- [Nix settings module and build resources](https://github.com/ojuny-project/ojuny-template/blob/main/modules/02-core/11-nixsettings.nix)
- [Settings GUI limitations](https://github.com/ojuny-project/ojuny-template/blob/main/docs/05-settings-gui-limitations.md)
- [Theme module](https://github.com/ojuny-project/ojuny-template/blob/main/modules/02-core/05-theme.nix)
- [Updates module](https://github.com/ojuny-project/ojuny-template/blob/main/modules/02-core/10-updates.nix)
- [ojuny CLI user guide](https://github.com/ojuny-project/ojuny-cli/blob/main/docs/user.md)
- [ojuny CLI reference](https://github.com/ojuny-project/ojuny-cli/blob/main/docs/cli-reference.md)
- [ojuny-patches documentation](https://github.com/ojuny-project/ojuny-cli/blob/main/docs/patches.md)
- [ojuny-patches man page](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-patches-cli/man/ojuny-patches.1.scd)
- [Patch registry README](https://github.com/ojuny-project/ojuny-patches#readme)
- [Agent design](https://github.com/ojuny-project/ojuny-template/blob/main/docs/11-agent.md)
