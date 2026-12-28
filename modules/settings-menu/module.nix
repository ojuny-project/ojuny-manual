{
  id = "settings-menu";
  title = "Settings menu";
  description = "nix-settings-gui window, save and rebuild flow, menu and option annotations, module shape limits.";
  order = 60;
  part = "Settings menu";
  requires = [ ];
  pages = [
    { title = "Settings menu"; file = "settings.md"; }
    { title = "Menu and option annotations"; file = "annotations.md"; }
  ];
}
