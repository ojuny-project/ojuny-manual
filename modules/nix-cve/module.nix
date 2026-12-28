{
  id = "nix-cve";
  title = "nix-cve";
  description = "Web panel that scans public flakes' NixOS configurations for vulnerabilities, tracks findings per host, and suggests advisory mitigations.";
  order = 409;
  part = "Tools";
  requires = [ ];
  pages = [
    {
      title = "nix-cve";
      file = "nix-cve.md";
    }
  ];
}
