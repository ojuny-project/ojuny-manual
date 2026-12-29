# Server modules repository

> Status: implemented. The repository provides the engine, contract, CLI, templates and reference modules.

## What this covers

The `ojuny-server-modules` repository: its role as the canonical engine and
default module registry for `ojuny-modular-server`, the repository output
contract, module metadata, page templates, factories, the service registry
contract, dependencies, reusable and meta modules, provenance, path safety,
the `server-modules` CLI and the initial module catalogue.

## Role

`ojuny-server-modules` is both the canonical engine and the default registry
for `ojuny-modular-server`. It provides:

- `serverModules.repository.ojuny-server-modules`, the default catalogue.
- `lib.mkRepository`, the validated repository builder.
- Backend factories such as `mkNextcloud`, `mkHydra` and `mkNginx`.
- `serverModulesEngine`, the flake-parts module that discovers repositories,
  imports installed pages and generates the manifest.
- `packages.server-modules` and `apps.server-modules`, the CLI.
- Templates for service, reusable and meta modules.
- The author-facing module contract documentation.

Additional module repositories import this repository and call
`lib.mkRepository`. They do not copy the engine, manifest generator, gate or
CLI. The repository README is intentionally short; the contract lives in
`docs/module-contract.md`.

## Repository output

A module repository is a flake exposing exactly this path:

```nix
serverModules.repository.<name> = {
  name = "<name>";
  url = "<declared url>";
  apiVersion = 1;
  baseContractVersion = 1;
  modules = {
    <id> = {
      id = "<id>";
      name = "Display name";
      description = "A description longer than one word.";
      version = 1;
      backendVersion = 1;
      kind = "service";
      factory = "mkExample";
      optionPath = "example";
      page = ./modules/<id>/page.nix;
      dependencies = [ ];
      requiresRepositories = [ "<repo>" ];
      reusable = false;
      defaultInstance = null;
    };
  };
};
```

A meta-module uses `kind = "meta"` and `members` instead of `factory`,
`optionPath`, `page`, `reusable` and `defaultInstance`. The repository flake
reads each module's metadata and exposes its factory under the metadata
`factory` name; the source file stays `factories/<id>.nix`.

`mkRepository` rejects malformed repository names, empty URLs, unsupported
version values, module IDs that do not match their key or grammar, missing
factory/option path/page for service and reusable modules, pages outside
`modules/<id>/page.nix`, a page not next to metadata naming the same ID,
meta-modules without members, malformed dependencies or members, local
references that do not resolve, invalid required repository names, invalid
`reusable` or `defaultInstance`, unknown metadata fields and duplicate
repository names across a repository set. Evaluation fails on a rejected
registration.

## Metadata and files

Every module has `modules/<id>/metadata.json` and `modules/<id>/README.md`.
Metadata fields are:

| Field | Meaning |
| --- | --- |
| `schemaVersion` | Metadata schema version, currently 1 |
| `id` | Module ID equal to the directory name |
| `name` | Display name |
| `description` | More than one word |
| `version` | Catalogue version |
| `backendVersion` | Option-shape version |
| `kind` | `service`, `reusable` or `meta` |
| `factory` | Factory attribute exported under `lib` |
| `optionPath` | Dotted option root under `ojuny` |
| `page` | `modules/<id>/page.nix` |
| `dependencies` | Local IDs or `<repo>:<id>` |
| `requiresRepositories` | Repository names that must be present and locked |
| `reusable` | `false` for a service, `true` for a reusable module |
| `defaultInstance` | Suggested first instance for a reusable module |
| `members` | Meta-module member references |

Unknown fields are rejected. A description of one word is rejected. A
meta-module has no factory, option path, page, reusable flag or default
instance.

## Page template

`modules/<id>/page.nix` is a text template with substitution tokens. The CLI
renders it to `modules/server/<name>.nix` and rejects a missing token or an
unknown `@token@`. Tokens are `@input@`, `@repo@`, `@id@`, `@rev@`,
`@backendVersion@`, `@factory@`, `@moduleName@`, `@name@`, `@optionRoot@`,
`@instanceName@`, `@optionPath@` and `@instance@`.

The rendered page starts with the provenance line:

```text
# @server-module repo=<repo> input=<input> id=<id> rev=<rev> backendVersion=<n>
```

It imports the factory from the locked input, passes the resolved name, option
root and optional instance, and declares one enable switch defaulting to off:

```nix
{ inputs, ... }:
{
  flake.modules.nixos.@moduleName@ = {
    imports = [
      (inputs.@input@.lib.@factory@ {
        name = "@name@";
        optionPath = "@optionRoot@";
        instance = @instance@;
      })
    ];

    config = {
      # @option widget = "switch"; label = "Enable @name@"; group = "Service";
      ojuny.@optionPath@.enable = false;
    };
  };
}
```

Rules: every `ojuny.<path> = ...` assignment carries its `@option` annotation
on the line above; annotated assignments are direct bindings in a plain
attribute set, never inside lists, functions, `lib.mkMerge`, `map`,
`forEach` or `lib.optionalAttrs`; the page declares no options; the factory
declares them. A module family may expose one switch per member, but every
service still defaults to off.

## Factories

A factory file returns two nested functions:

```nix
{ instance ? null, name ? null, optionPath ? null }:
{ config, lib, ... }:
{
  options.ojuny.example = { ... };
  config = { ... };
}
```

Rules:

- `instance` is `null` for a service and non-null for a reusable module. A
  factory rejects a missing instance when reusable and a non-null instance
  when not reusable.
- `name` defaults to `<id>` for a service and `<id>_<instance>` for a reusable
  instance. Under prefix mode the CLI passes `<repo>_<id>` or
  `<repo>_<id>_<instance>`.
- `optionPath` defaults to the metadata option path. Under prefix mode the
  CLI passes the prefixed root, for example `acme_media.movies`. A repository
  name may contain hyphens; the option-path prefix replaces them with
  underscores.
- The factory declares its option root and nested attributes explicitly and
  never splits a dotted string into an attribute path.
- Every user-facing default under `config.ojuny.<optionPath>` uses
  `lib.mkDefault`.
- Every factory registers `ojuny.services.<name>`.
- No factory declares `ojuny.backup` or a backup path.
- The factory does not depend on a Docker settings page or a container editor.
  A module that needs containers declares its own `virtualisation.oci-containers`
  configuration.
- The factory does not assume a backend is copied into the base server.

Nested families share an option root. For example `media-stack` uses
`optionPath = "media"` and declares `options.ojuny.media`; `media-movies` uses
`optionPath = "media.movies"`, declares `options.ojuny.${resolvedOptionPath}.movies`
explicitly, and depends on `media-stack` so the root exists.

## Service registry

Every factory registers its service in the base registry. Fields are `enable`,
`displayName`, `description`, `port`, `protocol`, `hostName`, `publicHost`,
`expose`, `proxy.*`, `dns.*`, `dashboard.*` and `health.*`. The base registry
in `ojuny-modular-server` has no backup field, and a module must not add one.

Exposure modes are `proxy` (Caddy generates an internal vhost and the firewall
does not open the service port), `direct` (the firewall opens the port on the
primary interface), `vpn-only` (reserved for VPN reachability) and `local`
(internal only, with no firewall opening). The default is `proxy` for web
services when the proxy is enabled.

## Dependencies and required repositories

A dependency is a local ID or `<repo>:<id>`. It must exist in the resolved
catalogue; a missing local dependency or missing dependency page is an error
or is installed in dependency order by the CLI. Dependency cycles are errors.
`requiresRepositories` names repositories that must be present and locked; a
module importing another repository's factory lists it there. A dependency
does not install a repository.

A meta-module is a catalogue bundle with no page. `install` and `ensure`
install its members and their missing dependencies in dependency order.
`reinstall` and `remove` are refused for a meta-module; operate on member pages
individually. Current member pages are not rewritten.

A reusable module declares `reusable = true` and a `defaultInstance` matching
`[a-z][a-z0-9_]*`. Each instance gets its own page, flake module, option
namespace `ojuny.<optionPath>.<instance>` and service registry entry.

## Provenance and path safety

The provenance header records repository, input, module ID, revision and
backend version. `server-modules check` reads it; orphaned and stale page
handling is on `Server modules` in `modular-server`.

The CLI rejects absolute page paths, `..` segments, symlinks, writes outside
`modules/server/`, a file name that differs from the resolved service ID, and
a header naming a different input or repository. It never writes to a store
path, flake input or backend path. Additions and removals are staged with Git
and never committed.

## Initial module catalogue

The generated `CATALOGUE.md` lists the reference modules:

| ID | Kind | Dependencies |
| --- | --- | --- |
| `cve` | service | none |
| `databases` | service | none |
| `hydra` | service | none |
| `media` | meta | its member pages |
| `media-downloads` | service | `media-stack` |
| `media-jellyfin` | service | `media-stack`, `media-movies`, `media-shows` |
| `media-movies` | service | `media-stack` |
| `media-music` | service | `media-stack` |
| `media-rescan` | service | `media-stack`, `media-movies`, `media-shows`, `media-music` |
| `media-shows` | service | `media-stack` |
| `media-stack` | service | none |
| `monitoring` | service | none |
| `nextcloud` | service | `databases` |
| `nginx` | reusable | none |
| `office` | service | `nextcloud` |
| `pihole` | service | none |

Every entry currently requires repository `ojuny-server-modules`. The
catalogue has version 1 and backend version 1 for each reference module.

## Repository and CLI limits

The CLI renders page templates and rejects the path cases on Provenance and
path safety. Operator commands and workflow are on `Server modules` in
`modular-server`. CLI exit codes are 0 success, 2 usage, 3 validation,
4 conflict, 5 missing dependency or required repository, 6 unsafe path, 7 Git
failure, 8 not installed, 9 stale page needing reinstall, and 10 manifest
missing or unreadable.

The repository does not implement backend copying, arbitrary URLs in pages,
dynamic option paths from dotted strings, or quoted option attribute paths.
There is no signature verification in the contract.

## Sources

- [ojuny-server-modules repository](https://github.com/ojuny-project/ojuny-server-modules)
- [Module contract](https://github.com/ojuny-project/ojuny-server-modules/blob/main/docs/module-contract.md)
- [Catalogue](https://github.com/ojuny-project/ojuny-server-modules/blob/main/CATALOGUE.md)
- [CLI documentation](https://github.com/ojuny-project/ojuny-server-modules/blob/main/docs/catalogue-cli.md)
- [Module contract meta](https://github.com/ojuny-project/ojuny-server-modules/blob/main/modules)
