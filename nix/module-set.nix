{ lib }:
let
  root = ./..;
  modulesDir = root + "/modules";

  hasManifest = name: builtins.pathExists (modulesDir + "/${name}/module.nix");

  entries = if builtins.pathExists modulesDir then builtins.readDir modulesDir else { };
  moduleNames = builtins.filter (
    name: entries.${name} == "directory" && hasManifest name
  ) (builtins.attrNames entries);

  validatePage =
    name: page:
    if !(page ? title) || !(page ? file) then
      throw "ojuny-manual: module ${name} has a page without title or file"
    else if !(builtins.pathExists (modulesDir + "/${name}/pages/${page.file}")) then
      throw "ojuny-manual: module ${name} page ${page.file} is missing"
    else
      page;

  validate =
    name: manifest:
    let
      pages = manifest.pages or [ ];
      validatedPages = map (validatePage name) pages;
      files = map (page: page.file) validatedPages;
      duplicateFiles = lib.filter (
        file: builtins.length (lib.filter (item: item == file) files) > 1
      ) (lib.unique files);
    in
    if (manifest.id or name) != name then
      throw "ojuny-manual: module ${name} declares id '${manifest.id or ""}'"
    else if !(manifest ? title) then
      throw "ojuny-manual: module ${name} has no title"
    else if !(manifest ? description) then
      throw "ojuny-manual: module ${name} has no description"
    else if pages == [ ] then
      throw "ojuny-manual: module ${name} has no pages"
    else if duplicateFiles != [ ] then
      throw "ojuny-manual: module ${name} repeats page files: ${lib.concatStringsSep ", " duplicateFiles}"
    else
      manifest
      // {
        id = name;
        part = manifest.part or manifest.title;
        order = manifest.order or 1000;
        requires = manifest.requires or [ ];
        pages = validatedPages;
      };

  catalog = builtins.listToAttrs (
    map (name: {
      name = name;
      value = validate name (import (modulesDir + "/${name}/module.nix"));
    }) moduleNames
  );

  allModuleIds = lib.sort (a: b: a < b) (builtins.attrNames catalog);

  compareModules =
    a: b:
    let
      moduleA = catalog.${a};
      moduleB = catalog.${b};
    in
    if moduleA.order != moduleB.order then moduleA.order < moduleB.order else a < b;

  resolveModuleIds =
    requested:
    let
      base = if builtins.elem "core" requested then requested else [ "core" ] ++ requested;
      unknown = builtins.filter (id: !(catalog ? ${id})) base;
      checked =
        if unknown != [ ] then
          throw "ojuny-manual: unknown module(s): ${lib.concatStringsSep ", " unknown}"
        else
          base;
      collect =
        seen: todo:
        if todo == [ ] then
          seen
        else
          let
            id = builtins.head todo;
            rest = builtins.tail todo;
            deps = catalog.${id}.requires;
            unknownDeps = builtins.filter (dep: !(catalog ? ${dep})) deps;
          in
          if unknownDeps != [ ] then
            throw "ojuny-manual: module ${id} requires unknown module(s): ${lib.concatStringsSep ", " unknownDeps}"
          else
            let
              newDeps = builtins.filter (dep: !(builtins.elem dep seen)) deps;
            in
            collect (lib.unique (seen ++ [ id ])) (rest ++ newDeps);
    in
    lib.sort compareModules (collect [ ] checked);

  resolve =
    { modules ? null, set ? null }:
    let
      requested =
        if set != null then
          set.modules or [ ]
        else if modules != null then
          modules
        else
          throw "ojuny-manual: resolve requires modules or set";
      ids = resolveModuleIds requested;
    in
    {
      inherit ids;
      modules = map (id: catalog.${id}) ids;
    };

  mkSummary =
    { title, modules }:
    let
      cover = "# Summary\n\n[${title}](core/index.md)\n";
      addModule =
        acc: module:
        let
          pages = builtins.filter (page: !(page.cover or false)) module.pages;
          lines = map (page: "- [${page.title}](${module.id}/${page.file})") pages;
        in
        if lines == [ ] then
          acc
        else
          acc
          // {
            ${module.part} = (acc.${module.part} or [ ]) ++ lines;
          };
      grouped = lib.foldl' addModule { } modules;
      parts = lib.unique (map (module: module.part) modules);
      body = lib.concatStrings (
        map (part: "\n# ${part}\n\n${lib.concatStringsSep "\n" grouped.${part}}\n") (
          builtins.filter (part: grouped ? ${part}) parts
        )
      );
    in
    cover + body;

  preconfiguredSets = import ./sets.nix;
  sets = preconfiguredSets // {
    full = {
      title = "Ojuny Manual";
      modules = allModuleIds;
    };
  };
in
{
  inherit catalog allModuleIds sets resolve mkSummary;
  moduleCount = builtins.length allModuleIds;
}
