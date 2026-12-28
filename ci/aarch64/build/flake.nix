{
  description = "ojuny-manual build CI target";

  inputs.target.url = "path:../../..";
  inputs.nixpkgs.follows = "target/nixpkgs";

  outputs =
    { self, target, nixpkgs }:
    let
      systems = [
        "aarch64-linux"
      ];

      mkFull =
        system:
        let
          pkgs = import nixpkgs { inherit system; };
          lib = pkgs.lib;
          packages = target.packages.${system} or { };
          packageEntries = lib.flatten (
            lib.mapAttrsToList (
              name: value:
              if lib.isDerivation value then
                [ { inherit name; path = value; } ]
              else if lib.isAttrs value then
                lib.mapAttrsToList (sub: package: { name = "${name}-${sub}"; path = package; }) (
                  lib.filterAttrs (_: lib.isDerivation) value
                )
              else
                [ ]
            ) packages
          );
          nixosOutputs = lib.mapAttrs (_: configuration: configuration.config.system.build.toplevel) (
            lib.filterAttrs (
              _: configuration:
              let
                toplevel = configuration.config.system.build.toplevel or null;
              in
              toplevel != null && toplevel.system == system
            ) (target.nixosConfigurations or { })
          );
          entries =
            packageEntries
            ++ lib.mapAttrsToList (name: path: {
              name = "system-${name}";
              inherit path;
            }) nixosOutputs;
        in
        pkgs.linkFarm "ojuny-manual-build-full-${system}" entries;
    in
    {
      hydraJobs = builtins.listToAttrs (
        map (system: {
          name = system;
          value = { full = mkFull system; };
        }) systems
      );
    };
}
