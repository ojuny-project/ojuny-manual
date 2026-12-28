{ lib, moduleSet }:
let
  root = ./..;
  version = "0.1.0";

  mkBook =
    {
      pkgs,
      modules ? null,
      title ? "Ojuny Manual",
      name ? "ojuny-manual-book",
    }:
    let
      resolved = moduleSet.resolve { inherit modules; };
      source = lib.cleanSource root;
      copyModules = lib.concatMapStrings (module: ''
        mkdir -p book-src/${module.id}
        cp -r ${source}/modules/${module.id}/pages/. book-src/${module.id}/
      '') resolved.modules;
      summary = moduleSet.mkSummary {
        inherit title;
        inherit (resolved) modules;
      };
    in
    pkgs.stdenvNoCC.mkDerivation {
      pname = name;
      inherit version;
      src = source;
      nativeBuildInputs = [ pkgs.mdbook ];
      buildPhase = ''
        runHook preBuild
        mkdir -p book-src
        ${copyModules}
        cat > book-src/SUMMARY.md <<'SUMMARY_EOF'
        ${summary}
        SUMMARY_EOF
        cat > book.toml <<'BOOK_EOF'
        [book]
        title = ${builtins.toJSON title}
        authors = ["Ojuny contributors"]
        language = "en"
        src = "book-src"

        [build]
        build-dir = "book"
        create-missing = false

        [output.html]
        git-repository-url = "https://github.com/ojuny-project/ojuny-manual"
        BOOK_EOF
        mdbook build
        runHook postBuild
      '';
      installPhase = ''
        runHook preInstall
        mkdir -p $out/share/ojuny-manual
        cp -r book $out/share/ojuny-manual/book
        cp -r book-src $out/share/ojuny-manual/md
        runHook postInstall
      '';
    };

  mkManual =
    {
      pkgs,
      modules ? null,
      title ? "Ojuny Manual",
      name ? "ojuny-manual",
    }:
    let
      book = mkBook {
        inherit pkgs modules title;
        name = "${name}-book";
      };
      lib' = pkgs.lib;
    in
    pkgs.runCommand "${name}-${version}" {
      pname = name;
      inherit version;
      nativeBuildInputs = [ pkgs.makeWrapper ];
      meta = {
        description = "Ojuny manual with an offline launcher and desktop entry";
        license = lib'.licenses.gpl3Plus;
        mainProgram = "ojuny-manual";
        platforms = lib'.platforms.linux;
      };
    } ''
      mkdir -p $out/bin $out/share/ojuny-manual $out/share/applications
      mkdir -p $out/share/icons/hicolor/scalable/apps

      cp -r ${book}/share/ojuny-manual/book $out/share/ojuny-manual/book
      cp -r ${book}/share/ojuny-manual/md $out/share/ojuny-manual/md
      install -Dm644 ${book}/share/ojuny-manual/md/SUMMARY.md $out/share/ojuny-manual/SUMMARY.md

      install -Dm755 ${root}/bin/ojuny-manual $out/bin/ojuny-manual
      install -Dm644 ${root}/share/applications/ojuny-manual.desktop $out/share/applications/ojuny-manual.desktop
      install -Dm644 ${root}/share/icons/hicolor/scalable/apps/ojuny-manual.svg $out/share/icons/hicolor/scalable/apps/ojuny-manual.svg

      wrapProgram $out/bin/ojuny-manual \
        --set OJUNY_MANUAL_HOME $out/share/ojuny-manual \
        --prefix PATH : ${
          lib'.makeBinPath [
            pkgs.bat
            pkgs.fzf
            pkgs.python3
            pkgs.xdg-utils
          ]
        }

      patchShebangs $out/bin
    '';
in
{
  inherit mkBook mkManual;
}
