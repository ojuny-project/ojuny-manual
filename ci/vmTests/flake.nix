{
  description = "ojuny-manual VM tests CI target";

  inputs.target.url = "path:../..";
  inputs.nixpkgs.follows = "target/nixpkgs";

  outputs =
    { self, target, nixpkgs }:
    let
      # x86_64 only: aarch64 VM tests wait for the builder.
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };
      lib = pkgs.lib;
      binaryInfo = builtins.fromJSON (builtins.readFile ../../binary-url.json);
      vmTests = import ../../tests/heavy-nix.nix {
        inherit pkgs binaryInfo;
      };
    in
    {
      hydraJobs.x86_64-linux.full = pkgs.linkFarm "ojuny-manual-vmTests-full-x86_64-linux" (
        lib.mapAttrsToList (name: path: { inherit name path; }) vmTests
      );
    };
}
