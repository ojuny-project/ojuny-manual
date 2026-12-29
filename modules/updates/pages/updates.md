# Updates and rollback

> Status: implemented in the template and tool sources. Commands, defaults and checker behavior are described from source and docs; no update, rollback or live check is recorded for this manual page.

## What this covers

How to update flake inputs by hand or with the optional GitHub workflow, validate and activate the result, roll back, and collect garbage. The update checker, graphical cleaner, and LAN cache have their own tool pages: see the `Simple Nix Update GUI` page in the `simple-nix-update-gui` module, the `nix-cleaner` page in the `nix-cleaner` module, and the `nix-cache-discovery` page in the `nix-cache-discovery` module.

## How Ojuny updates

Ojuny does not update a running system automatically. Scheduled Nix jobs change the store without changing the running generation: garbage collection removes old paths, and store optimisation hard-links duplicate paths. Packages and flake inputs move when you update flake inputs; the template itself moves when you merge upstream into your fork.

Persistent configuration is the flake repository.

## Update flake inputs

Update one named input with the CLI wrapper:

```sh
ojuny flake update nixpkgs
```

`ojuny flake update` requires at least one input name. To update every input at once with Nix directly:

```sh
nix flake update
```

Updating a lock file does not change the running system until activation. The `Build and rebuild` page in the `cli` module covers the context output and command forms.

### Optional GitHub workflow

Ojuny templates ship `.github/workflows/update-flake-inputs.yml`, which is off by default. On a fork, open the repository on GitHub, select the workflow under Actions, and click **Enable workflow**. That enables the weekly schedule and the **Run workflow** button. No repository variable or local command is involved.

The schedule runs only in a fork; the template repository skips it, so upstream does not update itself. The workflow runs `nix flake update`, checks the result with `nix flake check --no-build`, and pushes a `flake-update/<run>` branch. It opens a pull request when GitHub Actions is allowed to create pull requests; otherwise the run summary prints the compare link. A pull request created by the workflow token needs one **Approve workflows to run** click before CI starts.

Merging the pull request changes only `flake.lock`; the running system changes at the next rebuild. GitHub disables the schedule after 60 days without repository activity. A fork that ran Actions before the workflow existed may start the schedule on the next pull; disable the workflow in Actions if that is not wanted.

## Validate, build, and activate

Validate, build, and activate through the CLI:

```sh
ojuny flake validate
ojuny flake build
sudo ojuny flake activate --boot
```

The `Build and rebuild` page in the `cli` module owns command behavior, flags and exit-code details; the `ojuny CLI` page owns flake and host discovery.

For a large update, use boot activation and pick the new generation at the next boot; see the `Build and rebuild` page in the `cli` module and the `Lifecycle operations` page in the `lifecycle` module.

## Repo-sync checker

`simple-nix-update-gui` and its daemon are a repo-sync checker, not a package updater: they compare the installed system with the remote flake it was built from. The service is disabled by default in the template and can be enabled on the Updates page. Its options, daemon behavior, rebuild actions, cleaning action, and limits are on the `Simple Nix Update GUI` page in the `simple-nix-update-gui` module.

The template also ships a separate DMS updater policy on the same page. It defaults to no check, no notification, and no update; its advanced keys use runtime apply commands. Enabling one is a local choice and does not turn on Ojuny automatic updates.

`nix-monitor` is a separate Dux plugin; its GC and Rebuild actions and launcher behavior are on the `Components and troubleshooting` page in the `ojuny-desktop` module.

## Roll back

Every activation creates a generation. If an update breaks the desktop, reboot, open the boot menu, and select the previous generation. The `Lifecycle operations` page in the `lifecycle` module covers generation basics; the `Build and rebuild` page in the `cli` module covers the rollback prompt and argument forms.

From a running system:

```sh
sudo ojuny rebuild rollback
sudo ojuny flake rollback
sudo ojuny flake rollback 5
sudo ojuny flake generations
```

Rollback scope and generation retention are on the `Lifecycle operations` page in the `lifecycle` module.

## Garbage collection and the store

The template enables weekly automatic garbage collection with 30-day retention plus automatic store optimisation on the Nix settings page; the `Nix settings` page in the `core` module lists those settings. The CLI manual path is:

```sh
sudo ojuny flake gc --dry-run
sudo ojuny flake gc
```

`ojuny flake gc` requires root for the system profile and runs Nix garbage collection with the selected flags.

For graphical cleanup, see the `nix-cleaner` page in the `nix-cleaner` module. Cleaning unlinks selected roots through the `dev.den.nix-cleaner.clean` polkit action with `pkexec`, never `sudo`.

## LAN cache

The Nix settings page controls `nix-cache-discovery`, off by default in the template. For the daemon, discovery, proxy, availability states, `ncd` CLI, options and limits, see the `nix-cache-discovery` page in the `nix-cache-discovery` module. The `Nix settings` page in the `core` module lists the template defaults.

## Limits

- The template has no Ojuny-operated cache guarantee; software not available from the configured substituters is built locally. Build time is not measured by this manual.
- No flake update, rollback, checker run, or garbage collection is recorded as tested for this manual page.

## Sources

- [Template updates module](https://github.com/ojuny-project/ojuny-template/blob/main/modules/02-core/10-updates.nix)
- [Template lifecycle operations](https://github.com/ojuny-project/ojuny-template/blob/main/docs/07-lifecycle.md)
- [Input update workflow](https://github.com/ojuny-project/ojuny-template/blob/main/.github/workflows/update-flake-inputs.yml)
- [ojuny CLI user guide](https://github.com/ojuny-project/ojuny-cli/blob/main/docs/user.md)
- [ojuny CLI reference](https://github.com/ojuny-project/ojuny-cli/blob/main/docs/cli-reference.md)
- [ojuny man page](https://github.com/ojuny-project/ojuny-cli/blob/main/src/ojuny-cli/man/ojuny.1.scd)
- [simple-nix-update-gui README](https://github.com/ojuny-project/simple-nix-update-gui#readme)
- [simple-nix-update-gui module](https://github.com/ojuny-project/simple-nix-update-gui/blob/main/modules/nixos.nix)
- [nix-cleaner README](https://github.com/ojuny-project/nix-cleaner#readme)
- [nix-cache-discovery README](https://github.com/ojuny-project/nix-cache-discovery#readme)
- [nix-cache-discovery options](https://github.com/ojuny-project/nix-cache-discovery/blob/main/OPTIONS.md)
