{
  imports = [ ./common.nix ];

  services.lakefs-sync.routes = [
    {
      name = "lan";
      endpoint = "http://other:8000";
    }
  ];

  test.asserts.assertions.expected = [ "services.lakefs-sync.routes: names must be unique." ];
}
