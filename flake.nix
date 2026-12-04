{
  description = "Ojuny manual: the long-form guide, readable offline";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs, ... }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];

      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});

      binaryInfo =
        if builtins.pathExists ./binary-url.json then
          builtins.fromJSON (builtins.readFile ./binary-url.json)
        else
          null;

      mkBinary =
        {
          system,
          tag ? (
            if binaryInfo == null then throw "ojuny-manual: binary-url.json is missing" else binaryInfo.latest
          ),
          package ? "ojuny-manual",
        }:
        let
          release =
            if binaryInfo == null then
              throw "ojuny-manual: binary-url.json is missing"
            else
              binaryInfo.releases.${tag}
                or (throw "ojuny-manual: release '${tag}' is not recorded in binary-url.json");
          packageInfo =
            release.packages.${package}
              or (throw "ojuny-manual: package '${package}' is not recorded in release '${tag}'");
          pkgs = nixpkgs.legacyPackages.${system};
        in
        pkgs.callPackage ./nix/binary.nix {
          name = package;
          program = packageInfo.program or package;
          inherit (packageInfo) file;
          info = {
            inherit (binaryInfo) repo system;
            inherit (release) tag version;
            inherit (packageInfo) url hash;
          };
          postInstall = ''
            install -Dm644 ${./share/applications/ojuny-manual.desktop} "$out/share/applications/ojuny-manual.desktop"
            install -Dm644 ${./share/icons/hicolor/scalable/apps/ojuny-manual.svg} "$out/share/icons/hicolor/scalable/apps/ojuny-manual.svg"
          '';
        };

      mkBook =
        pkgs:
        pkgs.stdenvNoCC.mkDerivation {
          pname = "ojuny-manual-book";
          version = "0.1.0";
          src = pkgs.lib.cleanSource ./.;
          nativeBuildInputs = [ pkgs.mdbook ];
          buildPhase = ''
            mdbook build
          '';
          installPhase = ''
            mkdir -p $out/share/ojuny-manual
            cp -r book $out/share/ojuny-manual/book
          '';
        };

      mkManual =
        pkgs:
        let
          inherit (pkgs) lib;
          book = mkBook pkgs;
        in
        pkgs.runCommand "ojuny-manual-0.1.0"
          {
            pname = "ojuny-manual";
            version = "0.1.0";
            nativeBuildInputs = [ pkgs.makeWrapper ];
            meta = {
              description = "Ojuny manual with an offline launcher and desktop entry";
              license = lib.licenses.gpl3Plus;
              mainProgram = "ojuny-manual";
              platforms = lib.platforms.linux;
            };
          }
          ''
            mkdir -p $out/bin $out/share/ojuny-manual $out/share/applications
            mkdir -p $out/share/icons/hicolor/scalable/apps

            cp -r ${book}/share/ojuny-manual/book $out/share/ojuny-manual/book
            cp -r ${./src} $out/share/ojuny-manual/md
            install -Dm644 ${./src/SUMMARY.md} $out/share/ojuny-manual/SUMMARY.md

            install -Dm755 ${./bin/ojuny-manual} $out/bin/ojuny-manual
            install -Dm644 ${./share/applications/ojuny-manual.desktop} $out/share/applications/ojuny-manual.desktop
            install -Dm644 ${./share/icons/hicolor/scalable/apps/ojuny-manual.svg} $out/share/icons/hicolor/scalable/apps/ojuny-manual.svg

            wrapProgram $out/bin/ojuny-manual \
              --set OJUNY_MANUAL_HOME $out/share/ojuny-manual \
              --prefix PATH : ${
                lib.makeBinPath [
                  pkgs.bat
                  pkgs.fzf
                  pkgs.python3
                  pkgs.xdg-utils
                ]
              }

            patchShebangs $out/bin
          '';

      mkCheck =
        pkgs:
        let
          manual = mkManual pkgs;
        in
        pkgs.runCommand "ojuny-manual-check" { } ''
          test -f ${manual}/share/ojuny-manual/book/index.html
          test -f ${manual}/share/ojuny-manual/md/SUMMARY.md
          test -f ${manual}/share/ojuny-manual/md/offline.md

          ${pkgs.dash}/bin/dash -n ${./bin/ojuny-manual}

          ${manual}/bin/ojuny-manual --path
          test "$(${manual}/bin/ojuny-manual --path)" = "${manual}/share/ojuny-manual/md"
          ${manual}/bin/ojuny-manual --list | grep -xF 'Ojuny Manual' >/dev/null
          ${manual}/bin/ojuny-manual --list | grep -xF 'Reading offline' >/dev/null

          test -f ${manual}/share/applications/ojuny-manual.desktop
          grep -qx 'Exec=ojuny-manual --gui' ${manual}/share/applications/ojuny-manual.desktop
          grep -qx 'Terminal=false' ${manual}/share/applications/ojuny-manual.desktop
          grep -qx 'Actions=Terminal;' ${manual}/share/applications/ojuny-manual.desktop
          grep -qx 'Exec=ojuny-manual --tty' ${manual}/share/applications/ojuny-manual.desktop

          mkdir -p fakebin
          cat > fakebin/fzf <<'EOF'
          #!/bin/sh
          cat >/dev/null
          printf '%s\n' "$@" >> fzf-args
          printf 'offline.md\tReading offline\n'
          EOF
          chmod +x fakebin/fzf
          cat > fakebin/bat <<'EOF'
          #!/bin/sh
          for arg in "$@"; do
            case $arg in
              *.md) printf '%s\n' "$arg" > bat-arg ;;
            esac
          done
          EOF
          chmod +x fakebin/bat
          OJUNY_MANUAL_HOME=${manual}/share/ojuny-manual DISPLAY=:0 PATH="$PWD/fakebin:$PATH" \
            ${pkgs.dash}/bin/dash ${./bin/ojuny-manual} --tty
          grep -qxF -- '--with-nth=2' fzf-args
          grep -qxF -- '--delimiter=\t' fzf-args
          grep -qF -- '--preview=bat --style=plain --color=always --paging=never' fzf-args
          grep -qF -- '--no-input' fzf-args
          test "$(cat bat-arg)" = "${manual}/share/ojuny-manual/md/offline.md"

          grep -qF 'These are desktop session binds.' ${./src/usage/desktop.md}
          grep -qF 'The theme picker is a desktop session control.' ${./src/install/first-boot.md}

          touch $out
        '';
    in
    {
      packages = forAllSystems (
        pkgs:
        let
          manual = mkManual pkgs;
        in
        {
          default = manual;
          book = mkBook pkgs;
        }
        // (
          if binaryInfo != null && binaryInfo.system == pkgs.stdenv.hostPlatform.system then
            {
              ojuny-manual-binary = mkBinary { system = pkgs.stdenv.hostPlatform.system; };
            }
          else
            { }
        )
      );

      apps = forAllSystems (pkgs: {
        default = {
          type = "app";
          program = "${(mkManual pkgs)}/bin/ojuny-manual";
        };
        ci = {
          type = "app";
          program = "${
            pkgs.writeShellApplication {
              name = "ci";
              runtimeInputs = [ pkgs.nix ];
              text = ''
                exec nix flake check "$@"
              '';
            }
          }/bin/ci";
        };
      });

      checks = forAllSystems (
        pkgs:
        {
          default = mkCheck pkgs;

          compiler-builder-ci =
            let
              source = pkgs.lib.cleanSource ./.;
            in
            pkgs.runCommand "check-compiler-builder-ci"
              {
                nativeBuildInputs = [
                  pkgs.bash
                  pkgs.coreutils
                  pkgs.gnugrep
                  pkgs.gnused
                  pkgs.lychee
                  pkgs.python3
                ];
              }
              ''
                python3 ${./tests/compiler-builder/ci_checks.py} \
                  ${source}/.github/workflows/docs.yml ${source} ${pkgs.lychee}/bin/lychee
                touch $out
              '';

          compiler-builder-flake =
            let
              manual = mkManual pkgs;
              source = pkgs.lib.cleanSource ./.;
            in
            pkgs.runCommand "check-compiler-builder-flake"
              {
                nativeBuildInputs = [
                  pkgs.bash
                  pkgs.coreutils
                  pkgs.gnugrep
                  pkgs.gnused
                  pkgs.python3
                ];
              }
              ''
                bash ${./tests/compiler-builder/flake.sh} ${manual} ${source}
                touch $out
              '';

          hydra-jobs =
            assert builtins.attrNames self.hydraJobs == [ "x86_64-linux" ];
            assert self.hydraJobs.x86_64-linux ? full;
            pkgs.runCommand "check-hydra-jobs" { } ''
              touch $out
            '';

          manual-summary =
            let
              source = pkgs.lib.cleanSource ./.;
            in
            pkgs.runCommand "check-manual-summary"
              {
                nativeBuildInputs = [ pkgs.python3 ];
              }
              ''
                            python3 - ${source} <<'PY'
                import os
                import re
                import sys

                root = sys.argv[1]
                summary = os.path.join(root, "src/SUMMARY.md")
                if not os.path.exists(summary):
                    raise SystemExit("missing src/SUMMARY.md")
                text = open(summary, encoding="utf-8").read()
                missing = [
                    link
                    for link in re.findall(r"\]\(([^)]+\.md)\)", text)
                    if not os.path.exists(os.path.join(root, "src", link))
                ]
                if missing:
                    print("\n".join(missing))
                    raise SystemExit(1)
                PY
                            touch $out
              '';
        }
        // import ./tests/light-nix/checks.nix {
          inherit pkgs;
          lib = pkgs.lib;
          inherit
            self
            mkManual
            mkBook
            binaryInfo
            ;
        }
        // import ./tests/heavy-nix.nix {
          inherit pkgs binaryInfo;
        }
      );

      hydraJobs = {
        x86_64-linux =
          let
            pkgs = nixpkgs.legacyPackages.x86_64-linux;
            lib = pkgs.lib;
            packageOutputs = lib.filterAttrs (_: lib.isDerivation) self.packages.x86_64-linux;
            nixosOutputs = lib.mapAttrs (_: config: config.config.system.build.toplevel) (
              lib.filterAttrs (
                _: config:
                let
                  toplevel = config.config.system.build.toplevel or null;
                in
                toplevel != null && toplevel.system == "x86_64-linux"
              ) (self.nixosConfigurations or { })
            );
            outputs = lib.mapAttrsToList (name: path: { inherit name path; }) (packageOutputs // nixosOutputs);
          in
          packageOutputs
          // lib.mapAttrs' (name: path: lib.nameValuePair "system-${name}" path) nixosOutputs
          // {
            full =
              (pkgs.linkFarm "ojuny-manual-full" outputs)
              // {
                paths = builtins.map (output: output.path) outputs;
              };
            checks = self.checks.x86_64-linux;
          };
      };

      lib.mkBinary = mkBinary;
    };
}
