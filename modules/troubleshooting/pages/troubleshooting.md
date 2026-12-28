# Troubleshooting

> Status: pending and unverified. No entry below has a recorded run in this manual. Each entry is taken from the repository documentation and checked against the source where the source is available. Entries for unfinished or untested paths are labelled.

Entries are grouped by stage. Each gives cause, fix, cost and the point where the problem stops being local. Hardware profiles belong to the template's hardware coverage table.

## Install

### `experimental Nix feature 'nix-command' is disabled`

Cause: flake commands are off in the Nix configuration. Flakes and the `nix-command` feature must be enabled before running the setup app or any flake command.

Fix: add `experimental-features = nix-command flakes` to `/etc/nix/nix.conf` or the NixOS configuration, then start a new shell. The Ojuny Nix settings page enables both by default.

Cost: one rebuild when the setting is in the configuration. A hand edit to `/etc/nix/nix.conf` is lost on the next switch.

Stop if the setting is active and flake commands still fail. Open an issue with `nix --version` and the file that sets it.

### The installer cannot fetch inputs

Cause: the online images evaluate the template and download flake inputs. The machine has no route, or the link came up late. Offline images carry the default full system and locked inputs, but unusual hardware modules, out-of-tree drivers or optional patches can still need network or a cache.

Fix: connect a wired network before an online install, use an offline image for the default system, or add a cache. An unattended install does not configure Wi-Fi.

Cost: the offline image is larger and carries the default system only. A custom template may still need network for paths absent from the live store.

Stop if an offline install reports a missing store path. Open an issue with the path, image name and hardware.

### Custom clone or Git setup stops the install

Cause: the attended installer treats a bad template URL, bad branch, missing preparation app, bad HTTPS token, or a failed origin setup as a blocking error. It stops rather than warning and continuing.

Fix: close and reopen the installer from the `Install Ojuny` entry, return to the template or origin page, correct the details and retry. The installer writes `~/.git-credentials` only for an HTTPS repository URL with a token, with mode `0600`; SSH clones get no helper.

Cost: time to restart the install. A failed custom clone stops before `nixos-install`.

Stop if the URL, branch, token and template preparation app are valid and the error repeats. Open an issue with the template URL shape, branch and error text.

## Boot

### The display is broken in QEMU

Cause: plain VGA, QXL and 2D `virtio-vga` render the Wayland session incorrectly.

Fix: on `x86_64-linux`, use `virtio-vga-gl` with `-display gtk,gl=on`. On `aarch64-linux`, use `virtio-gpu-gl-pci` with AAVMF firmware and `-display gtk,gl=on`. The installer README gives full QEMU command lines for both architectures.

Cost: the host needs working 3D acceleration, and the guest has no fallback.

Stop if `gl=on` still gives a corrupted or blank session. Open an issue with the QEMU version, host GPU driver and guest log.

### Secure Boot left the system unbootable

Cause: Secure Boot is an optional manual UEFI flow. A wrong key, a firmware change, or clearing keys can remove the boot path, and there is no automatic rollback. Enrolling keys also changes PCR measurements and can make BitLocker ask for its recovery key.

Fix: confirm the BitLocker recovery key before enrolling. Do not use this flow on a BIOS or GRUB install. Use the Secure Boot settings card `Repair Secure Boot keys` in Setup Mode, or restore firmware settings and repeat Setup Mode and enrollment. On Framework, do not use `Erase all Secure Boot Settings`; delete PK, KEK and DB entries manually. If the machine cannot boot, recovery depends on firmware tools and backups.

Cost: firmware recovery, possibly a reinstall. User data is at risk when the disk cannot unlock.

Stop if the firmware has no Setup Mode or key enrollment always fails. Open an issue with the firmware version, boot mode, failed step and BitLocker state.

### `Ojuny Recovery` is missing or the recovery UKI is not built

Cause: the recovery switch may be off, the machine may not be booted as UEFI with the ESP mounted, the service may have failed, or the image is not built yet. The recovery UKI is x86_64 only. The built-in image is unsigned unless Lanzaboote keys exist.

Fix: check that `ojuny.recovery.enable` is on (it is on by default) and that the machine booted in UEFI mode. Check `ojuny recovery status` and `/var/lib/ojuny/recovery.json`. Run `sudo ojuny recovery rebuild` to start `ojuny-recovery.service`; inspect its journal if the manifest is missing. The build needs `/run/current-system/boot.json` or `/nix/var/nix/profiles/system/boot.json`.

Cost: one service start and, for Secure Boot, a signed UKI from the enrolled key bundle.

Stop if the service succeeds and the manifest is written but the firmware entry is missing. Check `ojuny bootorder status` and `sudo ojuny bootorder fix`, or boot ojuny once from the firmware menu so the boot order service restores the entry. The UKI does not protect against a corrupted ojuny ESP.

### The boot order changes after a Windows update

Cause: the firmware boot order service asserts only that `Linux Boot Manager` and `Ojuny Recovery` are the top two internal entries, in that order. It preserves external entries and other internal relative order. Windows can reset the order.

Fix: boot ojuny once from the firmware menu, and the boot order service restores the order on boot. From a running system, run `sudo ojuny bootorder fix` to start `ojuny-bootorder.service`, then check `ojuny bootorder status`.

Cost: one boot or service start. External entries keep their exact positions.

Stop if the service runs but the top two entries are still wrong. Check that the firmware is EFI, `efibootmgr` is available and the ESP partition metadata is readable. Open an issue with the `ojuny bootorder status` output.

### `Other systems` is missing or lists nothing

Cause: the optional rEFInd helper is off by default. The attended installer enables it when it detects another internal system, but a new drive needs a scan. The scan only looks at internal, non-removable, non-USB disks, and only sees EFI loaders. Under Secure Boot an unsigned helper is refused by the firmware.

Fix: check that `ojuny.multiboot.enable` is on, then run `sudo ojuny multiboot rescan` and check `ojuny multiboot status`. The status output shows helper signing state, Secure Boot and BitLocker state, scan time and detected systems. If the manifest is invalid, the status command exits 5 and suggests a rescan. After adding an internal drive, boot ojuny once, then reboot and select "Other systems".

Cost: a rescan or one boot. External and optical drives are never scanned.

Stop if the internal ESP is visible, the helper is signed under Secure Boot, and the target still does not appear. A Linux loader not on an ESP is outside the helper's reach. Open an issue with `ojuny multiboot status` output.

## Rebuild

### A build is killed with `signal: killed`

Cause: the build ran out of memory, and parallel jobs multiply peak memory. The template derives `ojuny.nix.maxJobs = "auto"` and `ojuny.nix.cores = 0` from `facter.json` CPU threads and physical memory, and applies `MemoryHigh`, `MemoryMax`, `MemorySwapMax` and `CPUQuota` limits to `nix-daemon.service` so a build over budget is contained in the build cgroup.

Fix: open Nix settings and lower "Max build jobs" to `1` and lower "Cores per job", or set these values in configuration and rebuild:

```nix
ojuny.nix.maxJobs = "1";
ojuny.nix.cores = 2;
```

Use `sudo ojuny rebuild boot` to make the lower-resource configuration the boot default without switching the running system. For a build-only check, `ojuny flake build --serial` passes `--option max-jobs 1` to the build.

Cost: a longer build. The template's memory and CPU cgroup limits are enforced by `nix-daemon.service`.

Stop if the build is killed with one job and low core count while `MemoryMax` is still being hit. Inspect `journalctl -u nix-daemon` and report the failed derivation, available memory and configured limits.

### A rebuild fails after an update

Cause: an updated input changed a module, package or option the host uses, or the flake evaluates to a failing host configuration.

Fix: reboot into the previous generation from the boot menu. Run `ojuny flake validate` and `ojuny flake build --serial` in the flake, then revert the commit or pin the changed input. Make the repaired change with `sudo ojuny rebuild boot` first so a failed boot can be caught at the boot menu, then `sudo ojuny rebuild` when ready.

Cost: one generation and time to re-download the reverted inputs.

Stop if validation fails with the input pinned and no local edits. Open an issue with the validation output and the input revision.

### `ojuny rebuild` reports no configuration for the hostname

Cause: `ojuny rebuild` resolves the host from `--host`, then the only configured host, then the current hostname. It still refuses to continue when the resolved host name does not equal the machine hostname unless `OJUNY_HOST` is set.

Fix: pass the configuration name explicitly with `--host <name>` or set `OJUNY_HOST=<name>`. Check the configured host with `ojuny flake status` or `ojuny doctor`.

Cost: no extra build, only the corrected command.

Stop if the host is configured and the same error repeats. Open an issue with the hostname, `nixosConfigurations` names and the command line.

## Desktop

### The display layout is wrong

Cause: the generated default resolution, refresh rate, scale or position does not match the monitor. The template starts with generic `eDP-1` and `HDMI-A-1` monitor rules.

Fix: open the Display page and set those four values before tuning gaps, borders or the bar. Replace generic monitor rules with the outputs the machine reports. Runtime changes are lost on reload or rebuild unless written back to the configuration.

Cost: a session reload or rebuild. If the screen is unreadable, switch to a TTY with `Ctrl+Alt+F2`, edit the display module and rebuild with `sudo ojuny rebuild`.

Stop if the settings do not apply after reconnecting the monitor. Open an issue with `ojuny display list` and the monitor model.

### The theme does not change after rebuild

Cause: the theme is generated into the Nix store and linked into the session. Activation repoints the links, but the running shell and compositor read their configuration at startup and do not reload by themselves. The Theme page's `Color palette` writes `ojuny.style.palette`, which derives `stylix.base16Scheme`; the running session can still show the old palette until restarted.

Fix: change `ojuny.style.palette` on the Theme page or in configuration, rebuild with `sudo ojuny rebuild`, then restart Dux Modular Shell with `ojuny dux restart`. If the compositor still uses the old palette, log out and back in. Restarting the compositor closes every window in the session. The settings GUI reload command is `dms kill && mmsg dispatch spawn_shell,dms run`.

Cost: a restart. Generated files under `~/.config/dms` are symlinks into the store and are not edited in place.

Stop if `~/.config/dms` points at the new store path and the shell still shows the old palette. Check `ojuny dux status` for the running version; an open session can keep its old process. Open an issue with the generation and the links that did not update.

## Updates

### The update GUI does not update packages

Cause: `simple-nix-update-gui` is a repository-sync checker, not a package updater. It compares the active system path with the evaluated system derivation for the configured flake URI and host. It and the DMS updater are off by default. In `nix-monitor`, the Rebuild button opens `nix-settings-gui`; it does not rebuild by itself and reports the launch as complete when the window closes, not when the build finishes. `nix-settings-gui` rebuilds only when its config contains a rebuild command.

Fix: update the intended input with `ojuny flake update <input>` or `nix flake update`, validate with `ojuny flake validate`, then apply the change with `sudo ojuny rebuild boot` for a safe boot-default update, followed by `sudo ojuny rebuild` when ready. The template default rebuild command in the GUI is `sudo ojuny rebuild`.

Cost: a manual update step and a rebuild. There is no automatic update of the running system.

Stop if the update succeeds and the rebuild fails. Use the rebuild entry above and check the failing input.

### A rollback did not restore everything

Cause: a rollback restores system generations only. It does not restore user files, Flatpak applications or runtime passwords with mutable users. Mutable account state survives a rollback because it is not part of the generation.

Fix: restore user data from backup, roll back Flatpaks separately, and set the password in the configuration when `users.mutableUsers` is false. Roll back from the boot menu with the previous generation, or with `sudo ojuny flake rollback` or `sudo ojuny rebuild rollback`. Check `ojuny flake generations` if the selected generation is unclear.

Cost: manual work per item. Unbacked data cannot be recovered. Generations also disappear when garbage collected.

Stop if the system generation itself is not restored. Open an issue with both generation numbers, the bootloader entry and the rollback command used.

## Patches

### A patch is installed but nothing changed

Cause: installation copies and stages one module and enables nothing. A patch can be installed but disabled, or the global `ojuny.patches` switch (the "Enable patches" control on the System page) can be off. The patch gate in `modules/patches/_gate.nix` exposes options but gates configuration on `ojuny.patches`, so a disabled patch has no effect. A module added by hand without `git add` is invisible to a flake and a rebuild reports an undefined option. The flake also needs a rebuild after enabling.

Fix: check `ojuny-patches list installed` and `ojuny-patches info <id>`. Enable the patch on its settings page, which sets `ojuny.patch.<name>.enable = true`, and confirm "Enable patches" is on. For a hand-copied module, stage it with `git add modules/patches/<id>.nix` or the settings GUI Sync button. Then rebuild with `sudo ojuny rebuild`.

Cost: a rebuild.

Stop if the module is staged, its enable switch and `ojuny.patches` are on, and it still has no effect. Open an issue with the patch ID, its path and `ojuny-patches info <id>` output.

### `ojuny-patches install` exits 5 or 6

Cause: the exit code names the failure:

- Exit 5 is a validation failure. It is returned when the pattern matches no patch, when a dependency ID is not found in the synced repositories, when metadata is missing or invalid, when the module does not parse, or when the patch does not define `flake.modules.<nixos|homeManager>.<id>`. The man page's command description says a missing dependency exits 5, while its exit-status table also lists 3 for "missing dependency"; the install code returns 5 for a missing dependency found through the repository lookup.
- Exit 6 is a conflict. It is returned for a dependency cycle, a pattern that matches several patches, a patch ID present in multiple repositories, or a legacy-file conflict.

Fix: run `ojuny-patches sync`, `ojuny-patches list available` and `ojuny-patches info <id>`, then install a missing dependency first or use an exact ID instead of a regular expression. A cycle must be fixed in the patch metadata. Use `ojuny-patches list installed` to check what is already present.

Cost: another patch and one more rebuild.

Stop if the dependency file is present and installed and the command still exits 5 or 6. Open an issue with the metadata, the pattern, and `ojuny-patches list installed` output.

### Removing a patch breaks evaluation

Cause: removing a patch module while its enable switch is still on leaves an option set without a declaration, and evaluation fails.

Fix: turn the patch switch off and rebuild first, then run `ojuny-patches remove <id>`, then rebuild again. The module can stay in the tree while disabled because the gate still declares its options. `remove` asks for confirmation unless `--yes` is given.

Cost: two rebuilds.

Stop if the switch is off, the module is removed and evaluation still fails on that option. Open an issue with the patch ID and the evaluation error.

## Tools

### `ojuny settings` opens a window instead of showing a page

Cause: `ojuny settings` opens `nix-settings-gui`, a persistent configuration editor. Most other `ojuny` commands change runtime state only and do not store values. `ojuny raw-settings <page>` opens the matching module in `$VISUAL`, `$EDITOR` or `nano`; `ojuny raw-settings --list` prints the page table. The agent CLI can inspect pages without opening the GUI with `ojuny-agent-cli settings show <page>` when the agent patch is installed.

Fix: use `ojuny settings` or `ojuny settings <page>` to edit persistent values, `ojuny raw-settings` to edit the module directly, and rebuild with `sudo ojuny rebuild`. Do not expect a runtime `ojuny` command to persist across reloads or rebuilds.

Cost: a rebuild for persistent changes.

Stop if a generated menu page does not show a control. The settings GUI reads `@option` annotations and has documented shape limits; annotated assignments must sit in a plain attribute set or directly inside a supported module shape, not in `lib.mkMerge`, a list literal, `map`, `forEach` or `lib.optionalAttrs`.

### Session commands fail with missing `dms` or no graphical session

Cause: `dms` and `mmsg` are installed by the Mango and Dux session, not by `ojuny-cli`, so they are not on the login or SSH `PATH`. Commands that need them exit 3 with a missing required command message and a hint to run from the Mango session. `ojuny system lock` and `ojuny toggle lockscreen` call `loginctl lock-session` for the active graphical session and exit 5 when no active graphical session exists. `ojuny doctor` reports missing `dms` and `mmsg` as `missing (no graphical session)`.

Fix: run session commands from the graphical session. Check `ojuny doctor` for backend availability. Power and session commands use `systemctl` and `loginctl`, may trigger a polkit prompt, and are not intended for a root shell.

Cost: no build. A missing desktop session cannot be controlled from SSH for session-only commands.

Stop if `dms` and `mmsg` are on `PATH` inside the session and the command still fails. Open an issue with `ojuny doctor` output and the session type.

### A CLI command is missing or fails with a usage error

Cause: the `ojuny` command surface is incomplete, and an older guide may name a command the installed binary does not expose. A missing backend exits 3; usage, validation and conflict errors use their documented codes. The man page installed with the package is the accurate record for that version.

Fix: check `ojuny --help` or `man ojuny`, and run `ojuny doctor` for flake, host, patch state and backend tools. Use the installed man page rather than an older guide when a category or subcommand is absent. `--dry-run` is honored in selected handlers such as `ojuny rebuild` and `ojuny flake gc`, and in `ojuny-agent-cli` sync, revert and lock, but it is not a uniform preview for every command.

Cost: no build when the command is absent; a package or template update is needed to gain a newer surface.

Stop if the installed man page lists the command and the backend is present but the command fails. Open an issue with the command, exit code and `ojuny doctor` output.

### The CLI or agent resolves the wrong flake or host

Cause: `ojuny` resolves the flake path from `--flake`, then `OJUNY_FLAKE`, then `flake_path` in `~/.config/nix-settings-gui/config.json`, then the current Git root. The host comes from `--host`, the only configured host, or the current hostname. `ojuny-agent-cli` read-only commands accept `--flake` and `--host`; mutating agent CLI commands reject `--flake` and always use the configured Ojuny flake. Agent status uses `--host`, `OJUNY_HOST` or the current hostname.

Fix: pass `--flake` and `--host` explicitly for read-only checks, or set `OJUNY_FLAKE` and the flake path in nix-settings-gui for the configured location. Check `ojuny flake status` or `ojuny-agent-cli status` to see the resolved flake and host. Do not point mutating agent CLI commands at another repository; they intentionally refuse `--flake`.

Cost: no build until the path or host is corrected.

Stop if the resolved path and host are correct and the command still fails. Open an issue with the command, resolved path and `ojuny doctor` output.

### A settings control does not appear

Cause: the settings GUI binds `@option` comments to the assignment directly below them. Annotations inside `lib.mkMerge`, a list of attribute sets, `map`, `forEach`, `lib.optionalAttrs`, or unsupported conditional shapes are not collected. The GUI also cannot create an option, and dynamic attribute names are not addressable.

Fix: move the annotated assignment to a plain attribute set or backend `config` set directly above the value. Keep gated logic separate with `lib.mkIf` around the configuration, not around the annotation. For a patch, follow the default wrapper and backend shape from the patch template.

Cost: a rebuild and reopening the settings page.

Stop if the control still does not render with the documented module shape. Open an issue with the module path and the `@option` annotation.

## Limits

Patches and agent patches are third-party Nix code evaluated with the privileges of the system configuration. Remove a patch you do not trust and report the problem to its repository. Disk failure, firmware bugs, and unsupported hardware are out of scope. No entry above has a recorded run in this manual.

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
