# nixpkgs-fexwrapped

> Status: implemented in the repository with evaluation and smoke checks. `DRAFT.md` remains the design record. No full application parity run on aarch64 is recorded.

## What this covers

`nixpkgs-fexwrapped` is a flake providing one host-aware Nix package configuration that works on both `x86_64-linux` and `aarch64-linux`. On x86 it uses native x86 nixpkgs. On aarch64 it uses native aarch64 nixpkgs when a package exists there, and replaces x86-only packages with FEX-wrapped x86 packages. `custom-overrides` can replace a working aarch64 package when another result is needed.

FEX runs x86 Linux executables on an aarch64 Linux host. A FEX-wrapped package keeps its complete x86 payload, including x86 libraries. Only executable entry points are wrapped. Libraries are never wrapped; x86 processes use them inside the FEX environment.

This page covers usage, routing, module layers, the FEX runtime and rootfs, template integration and limits.

## Inputs and outputs

Flake inputs:

- `nixpkgs`: host and guest package sets and the generated guest rootfs.
- `fex`: an independent FEX flake input with its own nixpkgs lock. It uses `git+https://github.com/FEX-Emu/FEX?submodules=1` because the `github` input scheme does not support FEX's declared submodules. It does not follow the main nixpkgs input, so FEX and nixpkgs update independently.
- `flake-parts`: organizes flake outputs.
- `nix-wrapper-modules`: optional wrapper-module helpers used by `custom/lib`.

Outputs:

- `lib`: inventory, selection, module, backend, overlay and package-set functions.
- `overlays.default`: host-aware routing overlay. It is the identity on x86 and routes packages on aarch64.
- `legacyPackages.x86_64-linux`: native x86 package set.
- `legacyPackages.aarch64-linux`: routed aarch64 package set.
- `packages.aarch64-linux.fex`: the selected FEX package from the FEX input.
- `checks.<system>`: evaluation and smoke checks.

## Usage

Include the overlay unconditionally in a configuration or package set that runs on both architectures:

```nix
{
  inputs.nixpkgs-fexwrapped.url = "github:example/nixpkgs-fexwrapped";

  # In a NixOS module or package set:
  # nixpkgs.overlays = [ inputs.nixpkgs-fexwrapped.overlays.default ];
}
```

On `x86_64-linux` the overlay returns no replacements. The routed package set can also be used directly through `legacyPackages.aarch64-linux`.

The Ojuny template already includes this flake input and includes `inputs.nixpkgs-fexwrapped.overlays.default` in its nixpkgs overlays. It also uses `packages.aarch64-linux.fex` for the cross-platform build patch binfmt registration when available. On an installed Ojuny system, apply template changes with `sudo ojuny rebuild`.

On `aarch64-linux`, looking up a routed package selects the result in this order:

1. A `custom-overrides` module, if one exists.
2. A `custom` module, if one exists.
3. A native aarch64 package from nixpkgs, if available.
4. An autowrap FEX package for a non-native runnable package.
5. A guest-only package with no wrapper.

## Layers

- `native`: enumerates guest packages, probes native aarch64 availability, records reasons, and optionally groups aliases by guest derivation path.
- `autowrap`: default generic FEX wrapping for packages with no native aarch64 build.
- `custom`: full custom FEX wrapper for packages where no working aarch64 package exists and autowrap does not work.
- `custom-overrides`: catch-all override for any package where a working aarch64 package exists but needs replacement, configuration or a better implementation.

The `custom-overrides` layer can modify a native aarch64 package, supply a native aarch64 package that nixpkgs does not provide, replace a native aarch64 package with a FEX-wrapped x86 package, override the x86 guest package before wrapping, or override autowrap configuration for a non-native package.

A package with both a `custom` module and a `custom-overrides` module is an evaluation error. A `custom` module targeting a native aarch64 package is also an evaluation error; use `custom-overrides` for that case.

### Native inventory

The inventory probes each candidate guest package for a usable native host package. A native candidate must exist in the host package set, evaluate to a derivation, be available on the host platform, not be marked broken, and resolve its derivation path. Non-native reasons include absent from the host set, not a derivation, host evaluation failure, platform unsupported, broken, and unavailable derivation path.

Inventory probing evaluates a large part of nixpkgs. An optional manifest cache can be supplied to `mkRoute` or `mkInventory`, keyed by nixpkgs revision, host system and guest system. The live inventory remains authoritative.

Alias grouping by guest derivation path is opt-in through `checkGuestDrv` because forcing derivation paths for all guest packages is expensive. Without it, attribute names are kept as separate packages.

### Module files

Modules live in `custom/` and `custom-overrides/`. Both forms are accepted:

```text
custom/<package>.nix
custom/<package>/default.nix
custom-overrides/<package>.nix
custom-overrides/<package>/default.nix
```

Module names are exact nixpkgs package attribute names. Alias names are rejected, duplicate definitions are rejected, and there is no central package list. Files are discovered from the filesystem.

A `custom` module receives `lib`, `pkgs`, `base`, `guestPkgs`, `guest`, `name`, `fex`, `rootfs` and `helpers` and returns a host derivation that runs on aarch64. For example:

```nix
{
  pkgs,
  hostSystem,
  guestSystem,
  guest,
  name,
  fex,
  rootfs,
  helpers,
  ...
}:
helpers.mkPackage {
  inherit pkgs hostSystem guestSystem rootfs name guest;
  backend = fex;
  env = {
    EXAMPLE_FLAG = "1";
  };
}
```

`helpers` is `custom/lib`. It exposes `mkPackage`, `mkFexPackage`, `mkWrapper`, `mkWrapperScript`, `mkRootfs`, `annotate`, and optional `nix-wrapper-modules` helpers `wrapperLib`, `wrapperModules`, `evalWrapperModule` and `evalWrapperConfig`. Use `mkWrapper` and `mkRootfs` for packages that need a fully custom derivation.

A `custom-overrides` module receives native and guest package information plus `helpers` from `custom-overrides/lib`. It can override a native package:

```nix
{ native, helpers, ... }:
helpers.overrideNativeAttrs native (old: {
  patches = (old.patches or [ ]) ++ [ ./my-fix.patch ];
});
```

Or replace it with a FEX-wrapped x86 package:

```nix
{
  pkgs,
  hostSystem,
  guestSystem,
  guest,
  name,
  fex,
  rootfs,
  helpers,
  ...
}:
helpers.mkPackage {
  inherit pkgs hostSystem guestSystem rootfs name guest;
  backend = fex;
  env = {
    EXAMPLE_MODE = "compat";
  };
}
```

`custom-overrides/lib` exposes `overrideNativeAttrs`, `overrideNative`, `replaceNative`, `wrapNative`, `overrideGuestAttrs`, `overrideGuest`, `overrideGuestPackage`, `mkPackage`, `mkFexWrapped`, `mkWrappedOverride`, `mkWrapper`, `mkWrapperScript`, `mkRootfs`, `annotate` and `annotateSource`. The `overrideGuestAttrs` helper can patch the x86 guest package before wrapping.

### Autowrap behavior

Autowrap handles the default case for a non-native package. It does not execute guest binaries during the build. It scans selected guest outputs for x86_64 ELF executables, initially under `bin`, `sbin` and `libexec`, using host tools that inspect file headers.

For each executable entry point it replaces the normal path with a host shell wrapper that invokes the FEX interpreter on the guest executable, passes arguments through, and applies the backend's guest environment and rootfs settings. Host loader variables such as aarch64 `LD_LIBRARY_PATH` and `LD_PRELOAD` are not leaked into the guest environment.

The complete guest package payload is retained. Non-executable files and x86 libraries remain x86 and are exposed through the guest closure. Guest `passthru` is not copied wholesale; only explicit wrapper metadata and module-provided passthru values are exposed.

Packages that autowrap cannot represent are recorded with a status and reason. A package with no x86 executable is marked `no-x86-executables`. Library-only packages are recorded as guest-only and are not inserted into the aarch64 package set as runnable wrappers, but they remain guest dependencies of wrapped packages. Complex output layouts, packages needing build-time guest execution, setuid or capability-dependent packages, and packages relying on argv0 behavior the backend cannot preserve belong in `custom` or `custom-overrides`.

Each wrapper output records wrapped entry points in `share/nixpkgs-fexwrapped/wrapped-executables` and a build-time status in `share/nixpkgs-fexwrapped/status`. Module-provided `status` and `reason` values are also stored in `meta.fexwrapped`.

## FEX runtime and rootfs

The FEX backend is selected from the independent `fex` flake input. The default package attribute is `default`, resolving `fex.packages.aarch64-linux.<packageAttr>`. A missing FEX output is an evaluation error naming the input and attribute; there is no fallback to `hostPkgs.fex`.

The rootfs is built from the main nixpkgs input's `guestPkgs`. It does not download an external rootfs. The backend provides a shared base rootfs built from guest glibc and base guest packages, and wrappers can select a per-package closure rootfs when needed. The FEX interpreter and its host closure are aarch64 packages from the FEX input; guest binaries, libraries and the rootfs are x86 packages from the main nixpkgs input; wrappers are aarch64 derivations depending on both.

A FEX-wrapped package pulls the selected FEX package, the generated x86 rootfs and the complete x86 guest package closure into its runtime closure. Adding a wrapped package to a NixOS system, profile or other runtime closure installs FEX and the rootfs automatically. Native results, including native custom overrides, do not depend on FEX.

Running a wrapper directly does not require binfmt. Binfmt is needed when a process outside a wrapper executes an x86 ELF directly, or when the Nix daemon builds x86 derivations. This flake does not register binfmt entries or change Nix settings.

## Development checks

```sh
nix flake check --no-build
nix flake check --all-systems --no-build
nix eval .#checks.aarch64-linux.contracts.contractJson --raw
nix eval .#legacyPackages.aarch64-linux.<x86-only-package>.name
```

Checks cover inventory shape and alias selection, module target rules, disjoint `custom` and `custom-overrides` sets, routing order, the x86 identity package set, wrapper metadata and executable maps, wrapper generation for a small x86 fixture when available, and source and closure metadata for native and FEX-wrapped results.

## Limits

- The entire FEX-wrapped package payload, including libraries, stays x86.
- Libraries are never wrapped. x86 libraries cannot satisfy aarch64 linking or aarch64 build dependencies.
- Uncached x86 derivations require an x86 builder, or FEX binfmt available to the Nix daemon and sandbox. Wrappers do not make x86 builds possible.
- Direct wrapper execution does not require binfmt. Binfmt is required for direct execution outside wrappers and for x86 builds.
- Complex output layouts, build-time guest execution, setuid helpers, services, graphics thunks, hardware acceleration and argv0-sensitive packages belong in `custom` or `custom-overrides`.
- The current targets are `x86_64-linux` identity routing and `aarch64-linux` FEX routing. macOS is not a target.
- Alias grouping by guest derivation path is opt-in through `checkGuestDrv`; without it, attribute names remain separate packages.
- Inventory probing is evaluation-heavy. A manifest cache is an optional cache, not a source of truth.
- The FEX input does not follow the main nixpkgs input, so FEX and nixpkgs updates are independent.
- A package with both a `custom` and a `custom-overrides` module is an error, and a `custom` module targeting a native aarch64 package is an error.

## Sources

- [nixpkgs-fexwrapped README](https://github.com/ojuny-project/nixpkgs-fexwrapped#readme)
- [Design draft](https://github.com/ojuny-project/nixpkgs-fexwrapped/blob/main/DRAFT.md)
- [Flake inputs and outputs](https://github.com/ojuny-project/nixpkgs-fexwrapped/blob/main/flake.nix)
- [Routing, module discovery and overlay](https://github.com/ojuny-project/nixpkgs-fexwrapped/blob/main/lib/default.nix)
- [FEX backend](https://github.com/ojuny-project/nixpkgs-fexwrapped/blob/main/autowrap/backends/fex.nix)
- [Native inventory](https://github.com/ojuny-project/nixpkgs-fexwrapped/blob/main/native/lib/default.nix)
- [Autowrap library](https://github.com/ojuny-project/nixpkgs-fexwrapped/blob/main/autowrap/lib/default.nix)
