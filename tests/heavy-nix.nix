{
  pkgs,
  binaryInfo,
  ...
}:
let
  latest = binaryInfo.releases.${binaryInfo.latest}.packages."ojuny-manual";
  bundle = pkgs.fetchurl {
    inherit (latest) url hash;
    name = latest.file;
  };
  busybox = pkgs.pkgsStatic.busybox;
in
{
  # INVENTORY: release.4.5
  release-4-5 = pkgs.testers.nixosTest {
    name = "ojuny-manual-bundle-without-store";
    nodes.machine = {
      system.stateVersion = "26.05";
      environment.systemPackages = [
        pkgs.coreutils
        pkgs.util-linux
      ];
    };
    testScript = ''
      start_all()
      machine.wait_for_unit("multi-user.target")
      machine.succeed("mkdir -p /tmp/no-store /tmp/manual-run /tmp/busybox-bin /tmp/rootbin")
      machine.succeed("cp ${bundle} /tmp/manual-run/ojuny-manual-x86_64")
      machine.succeed("cp ${busybox}/bin/busybox /tmp/busybox")
      machine.succeed("chmod +x /tmp/manual-run/ojuny-manual-x86_64 /tmp/busybox")
      machine.succeed("/tmp/busybox --install -s /tmp/busybox-bin")
      machine.succeed("ln -s /tmp/busybox /tmp/rootbin/sh")
      output = machine.succeed(
          "unshare -m sh -c 'mount --bind /tmp/rootbin /bin; mount --bind /tmp/no-store /nix; test ! -e /nix/store; export PATH=/tmp/busybox-bin; /tmp/manual-run/ojuny-manual-x86_64 --path'"
      ).strip()
      assert output.endswith("/md"), output
    '';
  };
}
