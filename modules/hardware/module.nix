{
  id = "hardware";
  title = "Hardware";
  description = "Shared hardware configuration: facter, nixos-hardware profiles, quirks, regenerate-hardware, coverage and matrix.";
  order = 100;
  part = "Hardware";
  requires = [ ];
  pages = [
    { title = "Hardware configuration"; file = "hardware.md"; }
    { title = "Hardware coverage and matrix"; file = "coverage.md"; }
  ];
}
