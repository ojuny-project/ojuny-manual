{
  id = "install";
  title = "Install";
  description = "ISO installation, setup script installation, minimal installer, offline images, live images and nix-connect installation.";
  order = 20;
  part = "Install";
  requires = [ ];
  pages = [
    { title = "Install routes overview"; file = "overview.md"; }
    { title = "Attended ISO install"; file = "attended-iso.md"; }
    { title = "Unattended ISO install"; file = "unattended-iso.md"; }
    { title = "Minimal installer"; file = "minimal-installer.md"; }
    { title = "Offline and discovery images"; file = "offline-and-discovery.md"; }
    { title = "Setup script install"; file = "setup-script.md"; }
    { title = "nix-connect install"; file = "nix-connect.md"; }
  ];
}
