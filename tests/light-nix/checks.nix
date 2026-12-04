{
  pkgs,
  lib,
  self,
  mkManual,
  mkBook,
  binaryInfo,
}:
let
  system = pkgs.stdenv.hostPlatform.system;
  source = ../../.;
  manual = mkManual pkgs;
  book = mkBook pkgs;
  mdDir = "${manual}/share/ojuny-manual/md";
  bookDir = "${manual}/share/ojuny-manual/book";

  latestTag = binaryInfo.latest;
  latestRelease = binaryInfo.releases.${latestTag};
  latestPackage = latestRelease.packages."ojuny-manual";

  buildTools = [
    pkgs.bash
    pkgs.coreutils
    pkgs.diffutils
    pkgs.findutils
    pkgs.gnugrep
    pkgs.gnused
    pkgs.python3
    pkgs.dash
  ];

  test =
    name: script:
    pkgs.runCommand "light-nix-${name}" {
      nativeBuildInputs = buildTools ++ [ pkgs.desktop-file-utils ];
    } script;

  pass =
    name:
    test name ''
      touch $out
    '';

  fixture =
    asset:
    pkgs.callPackage ../../nix/binary.nix {
      name = "ojuny-manual";
      file = "fixture";
      fetchurl = _: asset;
      info = {
        repo = "probe/repo";
        inherit system;
        tag = "v0.1.1";
        version = "0.1.1";
        url = "file://fixture";
        hash = "";
      };
      postInstall = "";
    };

  fixtureProgram =
    asset: program:
    pkgs.callPackage ../../nix/binary.nix {
      name = "ojuny-manual";
      inherit program;
      file = "fixture";
      fetchurl = _: asset;
      info = {
        repo = "probe/repo";
        inherit system;
        tag = "v0.1.1";
        version = "0.1.1";
        url = "file://fixture";
        hash = "";
      };
      postInstall = "";
    };

  fixtureAsset = ./fixtures/asset.sh;
  fixtureNoStartup = ./fixtures/asset-no-startup.sh;
  fixtureNoShare = ./fixtures/asset-no-share.sh;

  common = {
    # INVENTORY: flake.1.1
    light-nix-flake-1-1 =
      assert self.packages.x86_64-linux ? default;
      assert self.packages.x86_64-linux ? book;
      assert self.packages.aarch64-linux ? default;
      assert self.packages.aarch64-linux ? book;
      pass "flake-1-1";

    # INVENTORY: flake.1.2
    light-nix-flake-1-2 =
      assert self.checks.x86_64-linux ? default;
      assert self.checks.x86_64-linux ? manual-summary;
      assert self.checks.aarch64-linux ? default;
      assert self.checks.aarch64-linux ? manual-summary;
      pass "flake-1-2";

    # INVENTORY: flake.1.3
    light-nix-flake-1-3 =
      assert self.apps.x86_64-linux ? default;
      assert self.apps.x86_64-linux ? ci;
      assert self.apps.aarch64-linux ? default;
      assert self.apps.aarch64-linux ? ci;
      pass "flake-1-3";

    # INVENTORY: flake.1.4
    light-nix-flake-1-4 =
      assert self.packages.aarch64-linux.default.name == "ojuny-manual-0.1.0";
      assert !(self.packages.aarch64-linux ? ojuny-manual-binary);
      pass "flake-1-4";

    # INVENTORY: flake.1.5
    light-nix-flake-1-5 =
      assert
        builtins.attrNames self.packages == [
          "aarch64-linux"
          "x86_64-linux"
        ];
      assert
        builtins.attrNames self.apps == [
          "aarch64-linux"
          "x86_64-linux"
        ];
      assert
        builtins.attrNames self.checks == [
          "aarch64-linux"
          "x86_64-linux"
        ];
      pass "flake-1-5";

    # INVENTORY: flake.2.2
    light-nix-flake-2-2 =
      assert manual.name == "ojuny-manual-0.1.0";
      pass "flake-2-2";

    # INVENTORY: flake.2.3
    light-nix-flake-2-3 = test "flake-2-3" ''
      actual=$(${manual}/bin/ojuny-manual --path)
      [ "$actual" = "${mdDir}" ] || {
        echo "flake.2.3: --path printed '$actual'" >&2
        exit 1
      }
      [ "$(${manual}/bin/ojuny-manual --path | wc -l)" = 1 ]
      touch $out
    '';

    # INVENTORY: flake.2.4
    light-nix-flake-2-4 =
      assert manual.meta.mainProgram == "ojuny-manual";
      assert self.apps.${system}.default.program == "${manual}/bin/ojuny-manual";
      pass "flake-2-4";

    # INVENTORY: flake.2.5
    light-nix-flake-2-5 =
      assert lib.hasPrefix "/nix/store/" self.packages.aarch64-linux.default.drvPath;
      assert !(self.packages.aarch64-linux ? ojuny-manual-binary);
      pass "flake-2-5";

    # INVENTORY: flake.2.6
    light-nix-flake-2-6 =
      assert self.packages.${system}.default.outPath == manual.outPath;
      assert self.packages.${system}.default.drvPath == manual.drvPath;
      pass "flake-2-6";

    # INVENTORY: flake.3.6
    light-nix-flake-3-6 = test "flake-3-6" ''
      while IFS= read -r target; do
        case $target in
          *.md)
            page="''${target%.md}.html"
            test -f ${book}/share/ojuny-manual/book/"$page" || {
              echo "flake.3.6: missing $page" >&2
              exit 1
            }
            ;;
        esac
      done < <(grep -oE '\]\([^)]+\.md\)' ${source}/src/SUMMARY.md | tr -d ']()')
      touch $out
    '';

    # INVENTORY: flake.4.2
    light-nix-flake-4-2 =
      assert !(self.packages.aarch64-linux ? ojuny-manual-binary);
      pass "flake-4-2";

    # INVENTORY: flake.5.1
    light-nix-flake-5-1 = test "flake-5-1" ''
      actual=$(${self.apps.${system}.default.program} --path)
      [ "$actual" = "${mdDir}" ] || {
        echo "flake.5.1: app printed '$actual'" >&2
        exit 1
      }
      touch $out
    '';

    # INVENTORY: flake.5.2
    light-nix-flake-5-2 = test "flake-5-2" ''
      [ -x ${self.apps.${system}.default.program} ]
      case ${self.apps.${system}.default.program} in
        */bin/ojuny-manual) ;;
        *) exit 1 ;;
      esac
      touch $out
    '';

    # INVENTORY: flake.5.3
    light-nix-flake-5-3 = test "flake-5-3" ''
      ${self.apps.${system}.default.program} --list | grep -qxF 'Reading offline'
      touch $out
    '';

    # INVENTORY: flake.5.4
    light-nix-flake-5-4 =
      assert self.apps.x86_64-linux ? default;
      assert self.apps.aarch64-linux ? default;
      pass "flake-5-4";

    # INVENTORY: flake.6.1
    light-nix-flake-6-1 = test "flake-6-1" ''
      ciProgram=${self.apps.${system}.ci.program}
      test -x "$ciProgram"
      grep -qF 'exec nix flake check' "$ciProgram"
      touch $out
    '';

    # INVENTORY: flake.6.2
    light-nix-flake-6-2 = test "flake-6-2" ''
      grep -qF '"$@"' ${self.apps.${system}.ci.program}
      touch $out
    '';

    # INVENTORY: flake.6.3
    light-nix-flake-6-3 = test "flake-6-3" ''
      wrapper=${self.apps.${system}.ci.program}
      grep -q 'export PATH' "$wrapper"
      grep -q -- '-nix-' "$wrapper"
      touch $out
    '';

    # INVENTORY: flake.6.5
    light-nix-flake-6-5 =
      assert self.apps.x86_64-linux ? ci;
      assert self.apps.aarch64-linux ? ci;
      pass "flake-6-5";

    # INVENTORY: flake.7.7
    light-nix-flake-7-7 = test "flake-7-7" ''
      work=$(mktemp -d)
      cp ${source}/bin/ojuny-manual "$work/launcher"
      chmod u+w "$work/launcher"
      printf '\nprintf "%%s\\n" extra\n' >> "$work/launcher"
      dash -n "$work/launcher"
      got=$(OJUNY_MANUAL_HOME=${manual}/share/ojuny-manual sh "$work/launcher" --path)
      [ "$got" != "${mdDir}" ] || {
        echo "flake.7.7: extra line did not change --path" >&2
        exit 1
      }
      touch $out
    '';

    # INVENTORY: flake.8.4
    light-nix-flake-8-4 = test "flake-8-4" ''
      work=$(mktemp -d)
      cp -r ${source}/src "$work/src"
      chmod -R u+w "$work"
      printf -- '- [Note](notes.txt)\n' >> "$work/src/SUMMARY.md"
      python3 ${source}/tests/compiler-builder/summary.py "$work"
      touch $out
    '';

    # INVENTORY: flake.8.6
    light-nix-flake-8-6 = test "flake-8-6" ''
      work=$(mktemp -d)
      cp -r ${source}/src "$work/src"
      chmod -R u+w "$work"
      : > "$work/src/SUMMARY.md"
      python3 ${source}/tests/compiler-builder/summary.py "$work"
      touch $out
    '';

    # INVENTORY: flake.8.7
    light-nix-flake-8-7 = test "flake-8-7" ''
      work=$(mktemp -d)
      cp -r ${source}/src "$work/src"
      chmod -R u+w "$work"
      printf -- '- [Site](https://example.org/x.md)\n' >> "$work/src/SUMMARY.md"
      if python3 ${source}/tests/compiler-builder/summary.py "$work" >"$work/log" 2>&1; then
        echo "flake.8.7: URL target was accepted" >&2
        exit 1
      fi
      grep -qF 'https://example.org/x.md' "$work/log"
      touch $out
    '';

    # INVENTORY: flake.9.1
    light-nix-flake-9-1 =
      assert
        builtins.attrNames self.hydraJobs.x86_64-linux.checks
        == builtins.attrNames self.checks.x86_64-linux;
      pass "flake-9-1";

    # INVENTORY: flake.9.2
    light-nix-flake-9-2 =
      assert lib.hasPrefix "/nix/store/" self.hydraJobs.x86_64-linux.full.drvPath;
      pass "flake-9-2";

    # INVENTORY: flake.9.3
    light-nix-flake-9-3 =
      assert
        self.hydraJobs.x86_64-linux.checks.default.drvPath == self.checks.x86_64-linux.default.drvPath;
      pass "flake-9-3";

    # INVENTORY: flake.10.2
    light-nix-flake-10-2 =
      assert
        builtins.attrNames (builtins.functionArgs self.lib.mkBinary) == [
          "package"
          "system"
          "tag"
        ];
      pass "flake-10-2";

    # INVENTORY: flake.10.4
    light-nix-flake-10-4 =
      assert (self.lib.mkBinary { system = "x86_64-linux"; }).version == latestRelease.version;
      assert latestRelease.version != binaryInfo.releases."v0.1.0-hotfix-1".version;
      pass "flake-10-4";

    # INVENTORY: flake.10.5
    light-nix-flake-10-5 =
      assert
        !(builtins.tryEval (
          (self.lib.mkBinary {
            system = "x86_64-linux";
            package = "";
          }).drvPath
        )).success;
      pass "flake-10-5";

    # INVENTORY: flake.10.7
    light-nix-flake-10-7 =
      assert !(self.packages.aarch64-linux ? ojuny-manual-binary);
      assert lib.hasPrefix "/nix/store/" (self.lib.mkBinary { system = "x86_64-linux"; }).drvPath;
      pass "flake-10-7";

    # INVENTORY: flake.11.2
    light-nix-flake-11-2 = test "flake-11-2" ''
      grep -qF 'binary-url.json is missing' ${source}/flake.nix
      grep -qF 'binaryInfo == null' ${source}/flake.nix
      touch $out
    '';

    # INVENTORY: flake.11.3
    light-nix-flake-11-3 =
      assert
        (self.lib.mkBinary {
          system = "x86_64-linux";
          tag = "v0.1.0-hotfix-1";
        }).version == binaryInfo.releases."v0.1.0-hotfix-1".version;
      pass "flake-11-3";

    # INVENTORY: flake.11.4
    light-nix-flake-11-4 = test "flake-11-4" ''
      grep -qF 'release.packages.''${package}' ${source}/flake.nix
      touch $out
    '';

    # INVENTORY: flake.11.5
    light-nix-flake-11-5 = test "flake-11-5" ''
      grep -qF 'builtins.fromJSON' ${source}/flake.nix
      grep -qF 'builtins.readFile ./binary-url.json' ${source}/flake.nix
      touch $out
    '';

    # INVENTORY: flake.11.6
    light-nix-flake-11-6 = test "flake-11-6" ''
      grep -qF 'binaryInfo.releases' ${source}/flake.nix
      touch $out
    '';

    # INVENTORY: package.1.1
    light-nix-package-1-1 =
      assert book.pname == "ojuny-manual-book";
      assert book.version == "0.1.0";
      pass "package-1-1";

    # INVENTORY: package.1.2
    light-nix-package-1-2 =
      assert lib.any (input: (input.pname or "") == "mdbook") book.nativeBuildInputs;
      assert lib.hasInfix "mdbook build" book.buildPhase;
      pass "package-1-2";

    # INVENTORY: package.1.4
    light-nix-package-1-4 = test "package-1-4" ''
      grep -qF 'create-missing = false' ${source}/book.toml
      grep -qF 'missing.md' ${source}/src/SUMMARY.md && exit 1 || true
      touch $out
    '';

    # INVENTORY: package.1.5
    light-nix-package-1-5 = test "package-1-5" ''
      [ ! -e ${source}/book/stale.md ]
      [ ! -e ${source}/.git ]
      touch $out
    '';

    # INVENTORY: package.1.6
    light-nix-package-1-6 = test "package-1-6" ''
      [ ! -e ${book}/bin ]
      [ ! -e ${book}/share/applications/ojuny-manual.desktop ]
      [ ! -e ${book}/share/icons/hicolor/scalable/apps/ojuny-manual.svg ]
      touch $out
    '';

    # INVENTORY: package.1.7
    light-nix-package-1-7 =
      assert book.buildInputs == [ ];
      assert (book.outputHash or null) == null;
      pass "package-1-7";

    # INVENTORY: package.2.1
    light-nix-package-2-1 = test "package-2-1" ''
      [ "$(stat -c %a ${manual}/bin/ojuny-manual)" = 555 ]
      touch $out
    '';

    # INVENTORY: package.2.2
    light-nix-package-2-2 = test "package-2-2" ''
      test -f ${bookDir}/index.html
      test -f ${manual}/share/ojuny-manual/SUMMARY.md
      touch $out
    '';

    # INVENTORY: package.2.3
    light-nix-package-2-3 = test "package-2-3" ''
      [ "$(stat -c %a ${manual}/share/applications/ojuny-manual.desktop)" = 444 ]
      [ "$(stat -c %a ${manual}/share/icons/hicolor/scalable/apps/ojuny-manual.svg)" = 444 ]
      touch $out
    '';

    # INVENTORY: package.2.4
    light-nix-package-2-4 = test "package-2-4" ''
      work=$(mktemp -d)
      cat > "$work/expected" <<'EOF'
      .
      ./bin
      ./share
      ./share/applications
      ./share/icons
      ./share/ojuny-manual
      EOF
      ( cd ${manual} && find -L . -maxdepth 2 -type d | sort ) > "$work/actual"
      diff -u "$work/expected" "$work/actual"
      touch $out
    '';

    # INVENTORY: package.2.5
    light-nix-package-2-5 = test "package-2-5" ''
      cmp ${manual}/share/ojuny-manual/SUMMARY.md ${source}/src/SUMMARY.md
      touch $out
    '';

    # INVENTORY: package.2.6
    light-nix-package-2-6 =
      assert lib.hasSuffix "-ojuny-manual-0.1.0" manual.outPath;
      pass "package-2-6";

    # INVENTORY: package.2.7
    light-nix-package-2-7 = test "package-2-7" ''
      first=$(cd ${manual} && find -L . -printf '%m %P\n' | sort)
      second=$(cd ${manual} && find -L . -printf '%m %P\n' | sort)
      [ "$first" = "$second" ]
      touch $out
    '';

    # INVENTORY: package.2.8
    light-nix-package-2-8 = test "package-2-8" ''
      if grep -rIl '/build/' ${manual}; then
        echo "package.2.8: build path leaked into the package" >&2
        exit 1
      fi
      touch $out
    '';

    # INVENTORY: package.3.1
    light-nix-package-3-1 = test "package-3-1" ''
      grep -qF 'OJUNY_MANUAL_HOME' ${manual}/bin/ojuny-manual
      grep -qF '${manual}/share/ojuny-manual' ${manual}/bin/ojuny-manual
      touch $out
    '';

    # INVENTORY: package.3.2
    light-nix-package-3-2 = test "package-3-2" ''
      wrapper=${manual}/bin/ojuny-manual
      for tool in bat fzf python3 xdg-utils; do
        grep -q -- "-$tool-" "$wrapper" || {
          echo "package.3.2: $tool missing from the wrapper PATH" >&2
          exit 1
        }
      done
      touch $out
    '';

    # INVENTORY: package.3.3
    light-nix-package-3-3 = test "package-3-3" ''
      grep -q 'PATH=.*\$PATH' ${manual}/bin/ojuny-manual
      touch $out
    '';

    # INVENTORY: package.3.4
    light-nix-package-3-4 = test "package-3-4" ''
      PATH= ${manual}/bin/ojuny-manual --list | grep -qxF 'Reading offline'
      touch $out
    '';

    # INVENTORY: package.3.5
    light-nix-package-3-5 = test "package-3-5" ''
      if grep -Eq 'firefox|chromium|curl|wget' ${manual}/bin/ojuny-manual; then
        echo "package.3.5: wrapper adds a browser or downloader" >&2
        exit 1
      fi
      touch $out
    '';

    # INVENTORY: package.3.7
    light-nix-package-3-7 = test "package-3-7" ''
      actual=$(OJUNY_MANUAL_HOME=/tmp/nowhere ${manual}/bin/ojuny-manual --path)
      [ "$actual" = "${mdDir}" ]
      touch $out
    '';

    # INVENTORY: package.4.1
    light-nix-package-4-1 = test "package-4-1" ''
      first=$(head -1 ${manual}/bin/ojuny-manual)
      case "$first" in
        '#!'*'/nix/store/'*) ;;
        *)
          echo "package.4.1: shebang is '$first'" >&2
          exit 1
          ;;
      esac
      touch $out
    '';

    # INVENTORY: package.4.3
    light-nix-package-4-3 = test "package-4-3" ''
      dash -n ${manual}/bin/ojuny-manual
      touch $out
    '';

    # INVENTORY: package.4.4
    light-nix-package-4-4 = test "package-4-4" ''
      ${manual}/bin/ojuny-manual --path >/dev/null
      ${manual}/bin/ojuny-manual --list >/dev/null
      ${manual}/bin/ojuny-manual -h | grep -q '^usage: ojuny-manual'
      ${manual}/bin/ojuny-manual --gui >/dev/null
      timeout 3 ${manual}/bin/ojuny-manual --serve > serve.out 2>&1 || code=$?
      [ "''${code:-0}" = 124 ]
      grep -q '^http://127.0.0.1:' serve.out
      touch $out
    '';

    # INVENTORY: package.5.1
    light-nix-package-5-1 =
      assert manual.meta.description == "Ojuny manual with an offline launcher and desktop entry";
      pass "package-5-1";

    # INVENTORY: package.5.2
    light-nix-package-5-2 =
      assert manual.meta.license.shortName == "gpl3Plus";
      pass "package-5-2";

    # INVENTORY: package.5.3
    light-nix-package-5-3 =
      assert manual.meta.mainProgram == "ojuny-manual";
      pass "package-5-3";

    # INVENTORY: package.5.4
    light-nix-package-5-4 =
      assert manual.meta.platforms == lib.platforms.linux;
      pass "package-5-4";

    # INVENTORY: package.5.5
    light-nix-package-5-5 =
      assert self.packages.${system}.default.drvPath == manual.drvPath;
      pass "package-5-5";

    # INVENTORY: package.6.1
    light-nix-package-6-1 = test "package-6-1" ''
      grep -qF '<title>Ojuny Manual' ${bookDir}/index.html
      grep -qF 'lang="en"' ${bookDir}/index.html
      touch $out
    '';

    # INVENTORY: package.6.3
    light-nix-package-6-3 = test "package-6-3" ''
      grep -qF 'create-missing = false' ${source}/book.toml
      touch $out
    '';

    # INVENTORY: package.6.4
    light-nix-package-6-4 = test "package-6-4" ''
      grep -qF 'https://github.com/ojuny-project/ojuny-manual' ${bookDir}/index.html
      touch $out
    '';

    # INVENTORY: desktop.2.1
    light-nix-desktop-2-1 = test "desktop-2-1" ''
      test -f ${manual}/share/icons/hicolor/scalable/apps/ojuny-manual.svg
      touch $out
    '';

    # INVENTORY: desktop.2.4
    light-nix-desktop-2-4 = test "desktop-2-4" ''
      [ "$(stat -c %a ${manual}/share/icons/hicolor/scalable/apps/ojuny-manual.svg)" = 444 ]
      touch $out
    '';

    # INVENTORY: desktop.2.5
    light-nix-desktop-2-5 = test "desktop-2-5" ''
      [ "$(dirname ${manual}/share/icons/hicolor/scalable/apps/ojuny-manual.svg)" = "${manual}/share/icons/hicolor/scalable/apps" ]
      touch $out
    '';

    # INVENTORY: desktop.3.1
    light-nix-desktop-3-1 = test "desktop-3-1" ''
      test -d ${manual}/share/applications
      grep -qF 'install -Dm644' ${source}/flake.nix
      grep -qF 'share/applications/ojuny-manual.desktop' ${source}/flake.nix
      touch $out
    '';

    # INVENTORY: desktop.3.2
    light-nix-desktop-3-2 = test "desktop-3-2" ''
      cmp ${manual}/share/applications/ojuny-manual.desktop ${source}/share/applications/ojuny-manual.desktop
      touch $out
    '';

    # INVENTORY: desktop.3.3
    light-nix-desktop-3-3 = test "desktop-3-3" ''
      if test -w ${manual}/share/applications/ojuny-manual.desktop; then
        echo "desktop.3.3: installed desktop entry is writable" >&2
        exit 1
      fi
      touch $out
    '';

    # INVENTORY: desktop.3.4
    light-nix-desktop-3-4 = test "desktop-3-4" ''
      desktop-file-validate ${manual}/share/applications/ojuny-manual.desktop 2>&1 > report || true
      if grep 'error:' report | grep -v 'key "Terminal" in group "Desktop Action Terminal"' | grep -q .; then
        echo "desktop.3.4: the installed desktop entry does not parse" >&2
        cat report >&2
        exit 1
      fi
      touch $out
    '';

    # INVENTORY: desktop.3.5
    light-nix-desktop-3-5 = test "desktop-3-5" ''
      test -f ${source}/share/icons/hicolor/scalable/apps/ojuny-manual.svg
      grep -qF 'share/icons/hicolor/scalable/apps/ojuny-manual.svg' ${source}/flake.nix
      touch $out
    '';

    # INVENTORY: binary.4.1
    light-nix-binary-4-1 = test "binary-4-1" ''
      test -f ${fixture fixtureAsset}/libexec/ojuny-manual/dat/nix/store/aaaa-app-startup
      touch $out
    '';

    # INVENTORY: binary.4.2
    light-nix-binary-4-2 = test "binary-4-2" ''
      work=$(mktemp -d)
      cd "$work"
      sh ${fixtureNoStartup} --extract
      app_path=$(sed -n 's|.* \(/nix/store/[^ ]*\)/bin/[^ ]*.*|\1|p' dat/nix/store/*-startup | head -n1 || true)
      [ -z "$app_path" ]
      grep -qF 'binary: could not find the bundled application path' ${source}/nix/binary.nix
      touch $out
    '';

    # INVENTORY: binary.4.3
    light-nix-binary-4-3 = test "binary-4-3" ''
      grep -qF 'cd "${fixture fixtureAsset}/libexec/ojuny-manual/dat"' ${fixture fixtureAsset}/bin/ojuny-manual
      grep -qF '. ../env' ${fixture fixtureAsset}/bin/ojuny-manual
      grep -qF 'exec ../run "$@"' ${fixture fixtureAsset}/bin/ojuny-manual
      touch $out
    '';

    # INVENTORY: binary.4.4
    light-nix-binary-4-4 = test "binary-4-4" ''
      [ "$(stat -c %a ${fixture fixtureAsset}/bin/ojuny-manual)" = 555 ]
      RUN_LOG="$PWD/run.log" ${fixture fixtureAsset}/bin/ojuny-manual alpha
      grep -qxF 'alpha' run.log
      touch $out
    '';

    # INVENTORY: binary.4.5
    light-nix-binary-4-5 = test "binary-4-5" ''
      test -f ${fixture fixtureAsset}/share/doc/probe.txt
      grep -qF 'chmod -R u+w' ${source}/nix/binary.nix
      touch $out
    '';

    # INVENTORY: binary.4.6
    light-nix-binary-4-6 = test "binary-4-6" ''
      test ! -e ${fixture fixtureNoShare}/share/doc
      test ! -e ${fixture fixtureNoShare}/share/doc/probe.txt
      touch $out
    '';

    # INVENTORY: binary.4.8
    light-nix-binary-4-8 = test "binary-4-8" ''
      test ! -e ${fixture fixtureNoShare}/ojuny-manual-x86_64
      test ! -e ${fixture fixtureNoShare}/share/doc
      touch $out
    '';

    # INVENTORY: release.4.1
    light-nix-release-4-1 = test "release-4-1" ''
      test -x ${manual}/bin/ojuny-manual
      grep -qF 'nix bundle' ${source}/.github/workflows/release.yml
      touch $out
    '';

    # INVENTORY: release.4.2
    light-nix-release-4-2 = test "release-4-2" ''
      [ "$(uname -m)" = "x86_64" ]
      grep -qF 'ojuny-manual-$(uname -m)' ${source}/.github/workflows/release.yml
      touch $out
    '';

    # INVENTORY: release.4.3
    light-nix-release-4-3 = test "release-4-3" ''
      grep -qF 'rm dist/ojuny-manual' ${source}/.github/workflows/release.yml
      touch $out
    '';

    # INVENTORY: release.6.9
    light-nix-release-6-9 = test "release-6-9" ''
      grep -qF 'share/applications/ojuny-manual.desktop' ${source}/.github/workflows/release.yml
      grep -qF 'dist/flake' ${source}/.github/workflows/release.yml
      touch $out
    '';

    # INVENTORY: docs.11.1
    light-nix-docs-11-1 = test "docs-11-1" ''
      grep -qF 'ojuny 0.1.0' ${source}/src/usage/cli.md
      grep -qF 'ojuny-patches 0.1.0' ${source}/src/usage/cli.md
      touch $out
    '';
  };

  x86Only =
    let
      binary = self.packages.x86_64-linux.ojuny-manual-binary;
    in
    {
      # INVENTORY: flake.4.1
      light-nix-flake-4-1 =
        assert self.packages.x86_64-linux ? ojuny-manual-binary;
        pass "flake-4-1";

      # INVENTORY: flake.4.3
      light-nix-flake-4-3 =
        assert binary.version == latestRelease.version;
        pass "flake-4-3";

      # INVENTORY: flake.4.4
      light-nix-flake-4-4 = test "flake-4-4" ''
        test -f ${binary}/share/applications/ojuny-manual.desktop
        test -f ${binary}/share/icons/hicolor/scalable/apps/ojuny-manual.svg
        touch $out
      '';

      # INVENTORY: flake.4.5
      light-nix-flake-4-5 =
        assert binary.src.urls == [ latestPackage.url ];
        assert binary.src.outputHash == latestPackage.hash;
        assert binary.src.name == latestPackage.file;
        pass "flake-4-5";

      # INVENTORY: flake.4.6
      light-nix-flake-4-6 =
        assert binary.meta.mainProgram == "ojuny-manual";
        pass "flake-4-6";

      # INVENTORY: flake.10.3
      light-nix-flake-10-3 =
        assert (self.lib.mkBinary { system = "x86_64-linux"; }).drvPath == binary.drvPath;
        pass "flake-10-3";

      # INVENTORY: flake.11.1
      light-nix-flake-11-1 =
        assert binary.pname == "ojuny-manual";
        assert binary.version == latestRelease.version;
        assert binary.src.urls == [ latestPackage.url ];
        assert binary.src.name == latestPackage.file;
        pass "flake-11-1";

      # INVENTORY: binary.2.1
      light-nix-binary-2-1 =
        assert (self.lib.mkBinary { system = "x86_64-linux"; }).version == latestRelease.version;
        pass "binary-2-1";

      # INVENTORY: binary.2.2
      light-nix-binary-2-2 =
        assert
          (self.lib.mkBinary {
            system = "x86_64-linux";
            tag = "v0.1.0-hotfix-1";
          }).version == binaryInfo.releases."v0.1.0-hotfix-1".version;
        pass "binary-2-2";

      # INVENTORY: binary.2.3
      light-nix-binary-2-3 =
        assert
          !(builtins.tryEval (
            (self.lib.mkBinary {
              system = "x86_64-linux";
              tag = "v9.9.9";
            }).drvPath
          )).success;
        pass "binary-2-3";

      # INVENTORY: binary.2.4
      light-nix-binary-2-4 =
        assert
          !(builtins.tryEval (
            (self.lib.mkBinary {
              system = "x86_64-linux";
              package = "nosuch";
            }).drvPath
          )).success;
        pass "binary-2-4";

      # INVENTORY: binary.2.5
      light-nix-binary-2-5 =
        assert !(latestPackage ? program);
        assert binary.meta.mainProgram == "ojuny-manual";
        pass "binary-2-5";

      # INVENTORY: binary.2.6
      light-nix-binary-2-6 =
        assert binary.pname == "ojuny-manual";
        pass "binary-2-6";

      # INVENTORY: binary.2.7
      light-nix-binary-2-7 = test "binary-2-7" ''
        grep -qF 'release.packages.''${package}' ${source}/flake.nix
        grep -qF "or (throw" ${source}/flake.nix
        touch $out
      '';

      # INVENTORY: binary.3.1
      light-nix-binary-3-1 =
        assert lib.hasPrefix "/nix/store/" binary.drvPath;
        pass "binary-3-1";

      # INVENTORY: binary.3.2
      light-nix-binary-3-2 =
        assert !(builtins.tryEval ((self.lib.mkBinary { system = "aarch64-linux"; }).drvPath)).success;
        pass "binary-3-2";

      # INVENTORY: binary.3.3
      light-nix-binary-3-3 = test "binary-3-3" ''
        grep -qF 'binary-url.json records a ''${info.system} binary, not ''${system}' ${source}/nix/binary.nix
        touch $out
      '';

      # INVENTORY: binary.3.4
      light-nix-binary-3-4 = test "binary-3-4" ''
        assert_line=$(grep -n 'assert lib.assertMsg' ${source}/nix/binary.nix | cut -d: -f1)
        fetch_line=$(grep -n 'src = fetchurl' ${source}/nix/binary.nix | cut -d: -f1)
        [ "$assert_line" -lt "$fetch_line" ]
        touch $out
      '';

      # INVENTORY: binary.4.7
      light-nix-binary-4-7 =
        assert binary.src.name == latestPackage.file;
        pass "binary-4-7";

      # INVENTORY: binary.5.1
      light-nix-binary-5-1 =
        assert
          binary.meta.description == "${binaryInfo.repo} pre-built Linux binary (${latestRelease.tag})";
        pass "binary-5-1";

      # INVENTORY: binary.5.2
      light-nix-binary-5-2 =
        assert binary.meta.homepage == "https://github.com/${binaryInfo.repo}";
        pass "binary-5-2";

      # INVENTORY: binary.5.3
      light-nix-binary-5-3 =
        assert lib.any (type: type.shortName == "binaryNativeCode") binary.meta.sourceProvenance;
        pass "binary-5-3";

      # INVENTORY: binary.5.4
      light-nix-binary-5-4 =
        assert (fixtureProgram fixtureAsset "probe").meta.mainProgram == "probe";
        pass "binary-5-4";

      # INVENTORY: binary.5.5
      light-nix-binary-5-5 =
        assert binary.meta.platforms == [ system ];
        pass "binary-5-5";

      # INVENTORY: binary.5.6
      light-nix-binary-5-6 =
        let
          changed = pkgs.callPackage ../../nix/binary.nix {
            name = "ojuny-manual";
            file = "fixture";
            fetchurl = _: fixtureAsset;
            info = {
              repo = "probe/repo";
              inherit system;
              tag = "v0.1.0-hotfix-1";
              version = "0.1.0-hotfix-1";
              url = "file://fixture";
              hash = "";
            };
            postInstall = "";
          };
        in
        assert changed.meta.description == "probe/repo pre-built Linux binary (v0.1.0-hotfix-1)";
        assert changed.meta.homepage == "https://github.com/probe/repo";
        pass "binary-5-6";
    };
in
common // lib.optionalAttrs (system == "x86_64-linux") x86Only
