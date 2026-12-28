{
  id = "hardware-ci-server";
  title = "CI server hardware";
  description = "Hardware generation, sizing guidance, storage mounts and the aarch64 builder guest in the CI server template.";
  order = 108;
  part = "Hardware profiles";
  requires = [ ];
  pages = [
    { title = "CI server hardware"; file = "hardware-ci-server.md"; }
  ];
}
