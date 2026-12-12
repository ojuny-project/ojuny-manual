{
  description = "ojuny-manual checks CI target";

  inputs.target.url = "path:../..";
  inputs.nixpkgs.follows = "target/nixpkgs";

  outputs =
    { self, target, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];

      binaryInfo = builtins.fromJSON (builtins.readFile ../../binary-url.json);

      mkFull =
        system:
        let
          pkgs = import nixpkgs { inherit system; };
          lib = pkgs.lib;
          checks = (target.checks.${system} or { }) // import ../../tests/light-nix/checks.nix {
            inherit pkgs lib binaryInfo;
            self = target;
            mkManual = _: target.packages.${system}.default;
            mkBook = _: target.packages.${system}.book;
          };
        in
        pkgs.linkFarm "ojuny-manual-checks-full-${system}" (
          lib.mapAttrsToList (name: check: { inherit name; path = check; }) checks
        );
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
