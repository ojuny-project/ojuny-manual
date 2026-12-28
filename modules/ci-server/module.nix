{
  id = "ci-server";
  title = "CI server";
  description = "ojuny-ci-server: self-hosted headless CI server with Hydra, cache discovery, web GUI and nix-connect.";
  order = 270;
  part = "CI server";
  requires = [ ];
  pages = [
    { title = "CI server template"; file = "overview.md"; }
    { title = "CI server settings"; file = "settings.md"; }
    { title = "CI server operations"; file = "operations.md"; }
  ];
}
