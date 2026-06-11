pkgs:
pkgs.testers.runNixOSTest {
  name = "fdo-check";
  nodes = {
    manufacturer = {
      imports = [
        (import ./../module/fdo-module.nix)
      ];

      fdo.manufacturer-server.enable = true;
    };
    rendezvous = {
      imports = [
        (import ./../module/fdo-module.nix)
      ];

      fdo.rendezvous-server.enable = true;
    };
    owner = {
      imports = [
        (import ./../module/fdo-module.nix)
      ];

      fdo.owner-server.enable = true;
    };
    client = {
      imports = [
        (import ./../module/fdo-module.nix)
      ];

      fdo.client.enable = true;
    };
  };
  testScript = ''
    manufacturer.succeed("go-fdo-server --help");
    rendezvous.succeed("go-fdo-server --help");
    owner.succeed("go-fdo-server --help");
    client.succeed("go-fdo-client --help");
  '';
}
