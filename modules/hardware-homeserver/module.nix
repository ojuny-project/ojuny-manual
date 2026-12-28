{
  id = "hardware-homeserver";
  title = "Home server hardware";
  description = "Hardware and bootloader generation for the headless home server template, including storage mounts and a generated facter report.";
  order = 105;
  part = "Hardware profiles";
  requires = [ ];
  pages = [
    { title = "Home server hardware"; file = "hardware-homeserver.md"; }
  ];
}
