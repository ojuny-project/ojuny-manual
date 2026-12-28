{
  id = "core";
  title = "Core";
  description = "Core NixOS configuration, Nix settings, flake contract and manual overview shared by all Ojuny installs.";
  order = 10;
  part = "Core";
  requires = [ ];
  pages = [
    { title = "Overview"; file = "index.md"; cover = true; }
    { title = "System configuration"; file = "configuration.md"; }
    { title = "Nix settings"; file = "nix-settings.md"; }
    { title = "Flake module contract"; file = "flake-contract.md"; }
  ];
}
