{
  id = "cli";
  title = "CLI";
  description = "The ojuny command line: categories, commands, flake commands, build helpers and rebuild.";
  order = 40;
  part = "Command line";
  requires = [ ];
  pages = [
    { title = "ojuny CLI"; file = "ojuny.md"; }
    { title = "Commands"; file = "commands.md"; }
    { title = "Build and rebuild"; file = "build-and-rebuild.md"; }
  ];
}
