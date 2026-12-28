{
  id = "nix-cleaner";
  title = "nix-cleaner";
  description = "Visual Nix store analyzer that lists garbage collection roots, store paths and dependency trees, and cleans selected roots through a verified privileged helper.";
  order = 400;
  part = "Tools";
  requires = [ ];
  pages = [
    { title = "nix-cleaner"; file = "nix-cleaner.md"; }
  ];
}
