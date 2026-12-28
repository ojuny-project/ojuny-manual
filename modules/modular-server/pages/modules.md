# Server modules

> Status: implemented in the repository. The module contract and CLI are implemented in `ojuny-server-modules`; the integration fixture exercises install, ensure, remove and orphaned-page flows.

## What this covers

How `ojuny-modular-server` discovers server-modules repositories, enables a
repository, installs and removes service pages, resolves dependencies, handles
duplicate IDs and updates, and checks page provenance. The author-facing
contract is in the `ojuny-server-modules` repository.

## Repository discovery

A server-modules repository is a flake input that exposes
`serverModules.repository.<name>`. The base imports the
`serverModulesEngine` flake-parts module from `ojuny-server-modules`, which
iterates every flake input and registers each repository output it finds. An
input without `serverModules.repository` is ignored.

The default input is `github:ojuny-project/ojuny-server-modules`. Its
repository is enabled on the Server modules page. Additional repositories
default to disabled.

The flake input is the trust boundary and the registration mechanism. To add a
repository:

1. Add the flake input to `flake.nix` or use the Flake Inputs page.
2. Run `nix flake lock`.
3. Apply with `sudo ojuny rebuild`.
4. Enable the repository on the Server modules page unless it should stay
   inactive.

There is no arbitrary URL field and no separate repository URL list. The
engine compares the declared repository URL with the locked URL from
`flake.lock`, records both, and warns on a mismatch. The manifest is generated
from locked inputs at build time.

## Server modules page

The `server-modules` widget is available in both settings GUIs. It shows
repository configuration, the catalogue, page previews and installed pages.
Both GUIs call the `server-modules` CLI and do not reimplement the registry or
install logic.

Global configuration lives under `ojuny.servermodules`:

- `enable` controls the manifest and catalogue.
- `repositories.<name>.enable` enables or disables a repository.
- `repositories.<name>.prio` sets duplicate priority (default 0).
- `duplicatePolicy` is `priority` or `prefix` (default `priority`).

Installed pages are imported unconditionally even when the global switch is
off, because their options must remain declared. Disabling the global switch
suppresses the manifest and catalogue; it does not hide or disable installed
services. Each page owns its service enable switch.

## Catalogue from locked store paths

The catalogue and previews read the locked store paths and generated manifest
at `/etc/ojuny/server-modules/inputs.json`. Browsing and installing do not need
network access. There is no repository clone cache and no automatic sync
command. Add a repository by adding the input and locking it; update it with
`nix flake update <input>`.

A disabled repository leaves the catalogue and blocks new installs through the
widget. Installed pages from a disabled repository remain in the flake and
continue to evaluate; `server-modules check` reports them.

## Installing a page

Installing a module writes only a thin page under
`modules/server/<name>.nix` and stages it with `git add`. The backend and
factory stay in the module repository and are imported from the locked input.
Installation does not enable the service and does not rebuild the system.

After installing:

1. Enable the service on its page.
2. Apply with `sudo ojuny rebuild`.

The CLI equivalent is:

```console
server-modules install <repo>:<id>
```

The install flow resolves the repository, module, dependency graph and required
repositories, validates the input and lock, shows the source revision, backend
version, files to be written and overwrite status, renders the page and stages
it. `--yes` skips confirmation. A meta-module install behaves as `ensure`.

The generated page has a provenance header:

```text
# @server-module repo=<repo> input=<input> id=<id> rev=<rev> backendVersion=<n>
```

The page module name is `server-<name>`, and the page imports the factory from
the locked input. The service defaults to off.

## Dependencies, meta-modules and reusable modules

A dependency is a local module ID or `<repo>:<id>`. Missing dependency pages
are installed before the requested page, in dependency order. A dependency
that is not in the resolved catalogue is an error. A dependency cycle is an
error. `requiresRepositories` names repositories that must be present and
locked; a dependency does not install a repository.

A meta-module has no page of its own. It bundles members. `ensure` installs
every missing member page and missing dependencies:

```console
server-modules ensure <repo>:<meta-id>
```

`reinstall` and `remove` are refused for a meta-module; operate on member pages
individually.

A reusable module takes an instance name and gets its own page, flake module,
option namespace and service registry entry. The default name is
`<id>_<instance>`, or `<repo>_<id>_<instance>` under prefix mode. The instance
name must match `[a-z][a-z0-9_]*`.

## Duplicate IDs and priority

`duplicatePolicy = "priority"` is the default. The repository with the higher
`prio` wins. Equal priority on a duplicate is an error. Disabled repositories
do not participate.

`duplicatePolicy = "prefix"` renames only colliding IDs to `<repo>_<id>` and
prefixes their option path root to match. Repository name hyphens become
underscores in the option-path prefix. Unique IDs keep their names. Reusable
instances become `<repo>_<id>_<instance>`.

Installed pages are authoritative. Changing priority or the policy never
rewrites a page. `server-modules check` reports a page whose source is no
longer the resolved provider, and a new install uses the current policy. A page
behind the locked `backendVersion` is reported stale and requires an explicit
`reinstall`.

## Reinstall, update and remove

Update a repository, then check and reinstall stale pages:

```console
nix flake update <input>
sudo ojuny rebuild
server-modules check
server-modules reinstall <repo>:<id>
sudo ojuny rebuild
```

`reinstall` overwrites local edits after confirming with a list of files that
will be overwritten. A current page is never rewritten by `install` or
`ensure`.

To remove a module:

1. Disable the service on its page.
2. Apply with `sudo ojuny rebuild`.
3. Remove the page:

   ```console
   server-modules remove <repo>:<id>
   ```

4. Apply again with `sudo ojuny rebuild`.

The CLI stages removals with `git add -u`. Removal is refused while the page's
enable assignment is true, while another installed page depends on the module,
and for meta-modules. A page without a readable enable assignment requires
`--force`.

## Orphaned pages

If a flake input or repository is removed while pages from it remain,
evaluation fails with an assertion listing each orphaned file and the removal
command. Remove every page from the repository first, then remove the input,
run `nix flake lock` and rebuild. Silent deletion does not happen.

## CLI reference summary

The `server-modules` CLI reads the build-time manifest, renders pages, installs
and removes them, and reports drift. It runs as the user who owns the flake,
not as root. It writes only under `modules/server/`, rejects path traversal,
symlinks and unsafe paths, and stages additions and removals with Git without
committing.

Commands are `list`, `show`, `render`, `install`, `ensure`, `reinstall`,
`remove`, `check` and `new`. The CLI accepts `--flake`, `--manifest`, `--json`,
`--yes` and `--version`. Exit codes are documented in the module repository:
0 success, 2 usage, 3 validation, 4 conflict, 5 missing dependency or required
repository, 6 unsafe path, 7 Git failure, 8 not installed, 9 stale page needing
reinstall, 10 manifest missing or unreadable.

## Security and review

The page and backend evaluate with full configuration privileges. A module can
set any NixOS option, add packages and enable services. The preview never
executes module code; installing a page does not enable it or rebuild. Review
the page and source repository before installing. The install confirmation
shows source repository, locked revision, module ID, backend version,
dependencies, required repositories, exact files and overwrite status.

Secrets must not appear in page templates. A backend that needs a secret uses an
environment file, a systemd `EnvironmentFile` or a generated secret service.
The `ojuny-server` helper manages generated passwords under `/var/lib/ojuny`
and refuses password commands as a non-root user except through its own `sudo`
path. The base does not add the primary user to the `docker` group.

## Limits

- No repository clone cache; the catalogue reads locked store paths.
- No arbitrary module URL entry; the flake input is the registration.
- No signature verification.
- No module code execution during preview.
- No backend copy into the base repository.
- No automatic page rewrite after a priority or policy change.
- No dependency installation of a new repository; use `requiresRepositories`.
- No backup integration; the base registry has no `backup` field.
- No Docker settings page dependency; a module declares its own containers.
- The base module page currently installs from the canonical repository by
  default; additional repositories must be enabled explicitly.

## Sources

- [Module integration](https://github.com/ojuny-project/ojuny-modular-server/blob/main/docs/module-integration.md)
- [Security](https://github.com/ojuny-project/ojuny-modular-server/blob/main/docs/security.md)
- [Module system design](https://github.com/ojuny-project/ojuny-modular-server/blob/main/docs/design/02-module-system.md)
- [Lifecycle and security design](https://github.com/ojuny-project/ojuny-modular-server/blob/main/docs/design/06-lifecycle-security.md)
- [server-modules CLI](https://github.com/ojuny-project/ojuny-server-modules/blob/main/docs/catalogue-cli.md)
- [Engine implementation](https://github.com/ojuny-project/ojuny-server-modules/blob/main/engine/server-modules.nix)
