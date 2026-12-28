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

      moduleSet = import ./nix/module-set.nix { lib = nixpkgs.lib; };
      manualLib = import ./nix/manual.nix {
        inherit (nixpkgs) lib;
        inherit moduleSet;
      };
      setIds = builtins.attrNames moduleSet.sets;

      mkBookFor =
        pkgs: setId:
        let
          set = moduleSet.sets.${setId};
          name = if setId == "full" then "ojuny-manual-book" else "ojuny-manual-${setId}-book";
        in
        manualLib.mkBook {
          inherit pkgs;
          inherit (set) modules title;
          inherit name;
        };

      mkManualFor =
        pkgs: setId:
        let
          set = moduleSet.sets.${setId};
          name = if setId == "full" then "ojuny-manual" else "ojuny-manual-${setId}";
        in
        manualLib.mkManual {
          inherit pkgs;
          inherit (set) modules title;
          inherit name;
        };

      mkCheck =
        pkgs:
        let
          manual = mkManualFor pkgs "full";
        in
        pkgs.runCommand "ojuny-manual-check" { } ''
          test -f ${manual}/share/ojuny-manual/book/index.html
          test -f ${manual}/share/ojuny-manual/md/SUMMARY.md
          test -f ${manual}/share/ojuny-manual/md/ojuny-manual/offline.md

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
          printf 'ojuny-manual/offline.md\tReading offline\n'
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
          test "$(cat bat-arg)" = "${manual}/share/ojuny-manual/md/ojuny-manual/offline.md"

          touch $out
        '';

      mkModuleCheck =
        pkgs:
        let
          source = pkgs.lib.cleanSource ./.;
        in
        pkgs.runCommand "check-manual-modules"
          {
            nativeBuildInputs = [
              pkgs.bash
              pkgs.coreutils
              pkgs.gnugrep
              pkgs.python3
            ];
          }
          ''
            python3 ${./tests/check-module-pages.py} ${source}
            python3 ${./tests/check-manual-links.py} ${source}/modules
            if grep -rInE 'nix profile|nixos-rebuild' ${source}/modules ${source}/README.md; then
              echo "forbidden installation or rebuild command in manual source" >&2
              exit 1
            fi
            touch $out
          '';

      mkSetCheck =
        pkgs:
        let
          source = pkgs.lib.cleanSource ./.;
          books = nixpkgs.lib.genAttrs setIds (setId: mkBookFor pkgs setId);
          manuals = nixpkgs.lib.genAttrs setIds (setId: mkManualFor pkgs setId);
          checkSet =
            setId:
            let
              set = moduleSet.sets.${setId};
            in
            ''
              test -f ${books.${setId}}/share/ojuny-manual/book/index.html
              test -f ${manuals.${setId}}/share/ojuny-manual/md/SUMMARY.md
              test "$(${manuals.${setId}}/bin/ojuny-manual --path)" = "${manuals.${setId}}/share/ojuny-manual/md"
              ${manuals.${setId}}/bin/ojuny-manual --list | grep -xF ${pkgs.lib.escapeShellArg set.title} >/dev/null
              ${manuals.${setId}}/bin/ojuny-manual -h | grep '^usage: ojuny-manual' >/dev/null
              DISPLAY= ${manuals.${setId}}/bin/ojuny-manual --gui >/dev/null
              python3 ${./tests/check-manual-links.py} ${manuals.${setId}}/share/ojuny-manual/md
              mkdir -p fakebin-${setId}
              cat > fakebin-${setId}/fzf <<'EOF'
              #!/bin/sh
              cat >/dev/null
              printf 'core/index.md\tOjuny Manual\n'
              EOF
              chmod +x fakebin-${setId}/fzf
              cat > fakebin-${setId}/bat <<'EOF'
              #!/bin/sh
              for arg in "$@"; do
                case $arg in
                  *.md) printf '%s\n' "$arg" > bat-arg-${setId} ;;
                esac
              done
              EOF
              chmod +x fakebin-${setId}/bat
              OJUNY_MANUAL_HOME=${manuals.${setId}}/share/ojuny-manual PATH="$PWD/fakebin-${setId}:$PATH" \
                ${pkgs.dash}/bin/dash ${source}/bin/ojuny-manual --tty
              test "$(cat bat-arg-${setId})" = "${manuals.${setId}}/share/ojuny-manual/md/core/index.md"
              serve_code=0
              timeout 3 ${manuals.${setId}}/bin/ojuny-manual --serve > serve-${setId}.out 2>&1 || serve_code=$?
              test "$serve_code" = 124
              grep '^http://127.0.0.1:' serve-${setId}.out >/dev/null
            '';
        in
        pkgs.runCommand "check-manual-sets"
          {
            nativeBuildInputs = [
              pkgs.bash
              pkgs.coreutils
              pkgs.gnugrep
              pkgs.python3
              pkgs.dash
            ];
          }
          ''
            ${nixpkgs.lib.concatStringsSep "\n" (map checkSet setIds)}
            touch $out
          '';
    in
    {
      packages = forAllSystems (
        pkgs:
        let
          manuals = nixpkgs.lib.genAttrs setIds (setId: mkManualFor pkgs setId);
          books = nixpkgs.lib.genAttrs setIds (setId: mkBookFor pkgs setId);
        in
        {
          default = manuals.full;
          book = books.full;
        }
        // nixpkgs.lib.mapAttrs' (
          setId: manual: nixpkgs.lib.nameValuePair setId manual
        ) manuals
        // nixpkgs.lib.mapAttrs' (
          setId: book: nixpkgs.lib.nameValuePair "${setId}-book" book
        ) books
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
          program = "${(mkManualFor pkgs "full")}/bin/ojuny-manual";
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
          manual-modules = mkModuleCheck pkgs;
          manual-sets = mkSetCheck pkgs;

          manual-summary =
            let
              source = pkgs.lib.cleanSource ./.;
            in
            pkgs.runCommand "check-manual-summary"
              {
                nativeBuildInputs = [
                  pkgs.python3
                  pkgs.gnugrep
                ];
              }
              ''
                python3 ${./tests/check-module-pages.py} ${source}
                python3 ${./tests/check-manual-links.py} ${source}/modules
                touch $out
              '';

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
              manual = mkManualFor pkgs "full";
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
        }
      );

      lib = {
        modules = moduleSet.catalog;
        sets = moduleSet.sets;
        mkBook = args: manualLib.mkBook args;
        mkManual = args: manualLib.mkManual args;
        mkBinary = mkBinary;
      };
    };
}
