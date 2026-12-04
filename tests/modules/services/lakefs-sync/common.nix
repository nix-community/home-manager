{ config, ... }:
{
  services.lakefs-sync = {
    enable = true;
    package = config.lib.test.mkStubPackage { name = "lakefs-sync"; };
    host = "laptop";
    repository = "files";
    credentialsFile = "/run/secrets/lakefs.json";
    routes = [
      {
        name = "lan";
        endpoint = "http://lakefs.lan:8000";
      }
      {
        name = "tailnet";
        endpoint = "https://lakefs.example.ts.net";
      }
    ];
    exclude = [ "node_modules" ];
    maxDuration = 1200;
    folders = {
      Documents = { };
      Projects.exclude = [ "/build" ];
      Archive.mode = "copy";
      "Recovery/${config.services.lakefs-sync.host}" = {
        path = "/var/lib/recovery";
        mode = "push";
      };
    };
  };
}
