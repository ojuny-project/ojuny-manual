{
  minimal = {
    title = "Ojuny Manual: Minimal";
    modules = [
      "install"
      "users"
      "hardware"
      "hardware-minimal"
      "minimal"
    ];
  };

  mainline = {
    title = "Ojuny Manual: Mainline";
    modules = [
      "install"
      "users"
      "cli"
      "patches"
      "settings-menu"
      "updates"
      "networking"
      "storage"
      "audio"
      "graphics"
      "secure-boot"
      "multiboot"
      "recovery"
      "lifecycle"
      "agent"
      "troubleshooting"
      "hardware"
      "hardware-mainline"
      "mainline"
      "ojuny-desktop"
      "nix-cleaner"
      "nix-regedit"
      "nix-shell-gui"
      "simple-nix-update-gui"
      "ojuny-welcome"
      "nix-connect"
      "nix-cache-discovery"
      "nix-builder-discovery"
      "ojuny-liveimg"
      "ojuny-login-splash"
      "ojuny-manual"
      "raven"
      "wvkbd"
      "nixpkgs-fexwrapped"
    ];
  };

  pro = {
    title = "Ojuny Manual: Pro";
    modules = [
      "install"
      "users"
      "cli"
      "patches"
      "settings-menu"
      "updates"
      "networking"
      "storage"
      "audio"
      "graphics"
      "secure-boot"
      "multiboot"
      "recovery"
      "lifecycle"
      "troubleshooting"
      "hardware"
      "hardware-pro"
      "pro"
      "pro-desktop"
      "nix-connect"
      "ojuny-manual"
    ];
  };

  console = {
    title = "Ojuny Manual: Console";
    modules = [
      "install"
      "users"
      "cli"
      "patches"
      "updates"
      "networking"
      "storage"
      "audio"
      "graphics"
      "secure-boot"
      "recovery"
      "lifecycle"
      "troubleshooting"
      "hardware"
      "hardware-console"
      "console"
      "console-desktop"
      "nix-web-gui"
      "nix-connect"
      "nix-cache-discovery"
      "ojuny-liveimg"
      "ojuny-manual"
    ];
  };

  homeserver = {
    title = "Ojuny Manual: Home Server";
    modules = [
      "install"
      "users"
      "cli"
      "patches"
      "updates"
      "networking"
      "storage"
      "secure-boot"
      "recovery"
      "lifecycle"
      "troubleshooting"
      "hardware"
      "hardware-homeserver"
      "homeserver"
      "nix-web-gui"
      "nix-connect"
      "nix-cache-discovery"
      "nix-cve"
      "ojuny-manual"
    ];
  };

  modular-server = {
    title = "Ojuny Manual: Modular Server";
    modules = [
      "install"
      "users"
      "cli"
      "patches"
      "updates"
      "networking"
      "storage"
      "recovery"
      "lifecycle"
      "troubleshooting"
      "hardware"
      "hardware-modular-server"
      "modular-server"
      "server-modules"
      "nix-web-gui"
      "nix-connect"
      "nix-cache-discovery"
      "ojuny-manual"
    ];
  };

  obunny = {
    title = "Ojuny Manual: Obunny";
    modules = [
      "install"
      "users"
      "cli"
      "patches"
      "settings-menu"
      "updates"
      "networking"
      "storage"
      "audio"
      "graphics"
      "secure-boot"
      "multiboot"
      "recovery"
      "lifecycle"
      "troubleshooting"
      "hardware"
      "hardware-obunny"
      "obunny"
      "obunny-desktop"
      "ojuny-manual"
    ];
  };

  ci-server = {
    title = "Ojuny Manual: CI Server";
    modules = [
      "install"
      "users"
      "cli"
      "updates"
      "networking"
      "storage"
      "recovery"
      "lifecycle"
      "troubleshooting"
      "hardware"
      "hardware-ci-server"
      "ci-server"
      "nix-web-gui"
      "nix-connect"
      "nix-cache-discovery"
      "ojuny-manual"
    ];
  };

  fleet = {
    title = "Ojuny Manual: Fleet";
    modules = [
      "install"
      "users"
      "cli"
      "patches"
      "updates"
      "networking"
      "storage"
      "recovery"
      "lifecycle"
      "troubleshooting"
      "hardware"
      "hardware-fleet"
      "fleet"
      "nix-web-gui"
      "nix-connect"
      "nix-cache-discovery"
      "ojuny-manual"
    ];
  };

  cluster = {
    title = "Ojuny Manual: Cluster";
    modules = [
      "install"
      "users"
      "cli"
      "updates"
      "networking"
      "storage"
      "recovery"
      "lifecycle"
      "troubleshooting"
      "hardware"
      "hardware-cluster"
      "cluster"
      "nix-connect"
      "nix-cache-discovery"
      "ojuny-manual"
    ];
  };

  pentest-server = {
    title = "Ojuny Manual: Pentest Server";
    modules = [
      "install"
      "users"
      "cli"
      "updates"
      "networking"
      "storage"
      "secure-boot"
      "recovery"
      "lifecycle"
      "troubleshooting"
      "hardware"
      "hardware-pentest-server"
      "pentest-server"
      "nix-connect"
      "nix-cache-discovery"
      "nix-cve"
      "ojuny-manual"
    ];
  };
}
