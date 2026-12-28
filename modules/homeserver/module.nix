{
  id = "homeserver";
  title = "Home server";
  description = "ojuny-home-server-template: base server, panel, LDAP, Nextcloud, services, network, storage, backup and recovery.";
  order = 240;
  part = "Home server";
  requires = [ ];
  pages = [
    { title = "Home server template"; file = "overview.md"; }
    { title = "Services"; file = "services.md"; }
    { title = "Network"; file = "network.md"; }
    { title = "Storage"; file = "storage.md"; }
    { title = "Backup"; file = "backup.md"; }
    { title = "Recovery"; file = "recovery.md"; }
  ];
}
