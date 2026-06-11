pkgs:
let
  keys = pkgs.callPackage ./example_keys.nix { };
  debug_ssh_access =
    host_port:
    {
      config,
      ...
    }:
    {
      services.openssh = {
        enable = true;
        settings = {
          PermitRootLogin = "yes";
          PermitEmptyPasswords = "yes";
        };
      };
      security.pam.services.sshd.allowNullPassword = true;
      virtualisation.forwardPorts = [
        {
          from = "host";
          host.port = host_port;
          guest.port = 22;
        }
      ];
    };
in
pkgs.testers.runNixOSTest {
  name = "fdo-check";
  nodes = {
    manufacturer = {
      imports = [
        (import ./../module/fdo-module.nix)
        (debug_ssh_access 2000)
      ];

      fdo.manufacturer-server = {
        enable = true;
        manufacturer-key = keys.manufacturer.key;
        device-ca-key = keys.device-ca.key;
        device-ca-cert = keys.device-ca.cert;
        owner-cert = keys.owner.cert;
      };
    };
    rendezvous = {
      imports = [
        (import ./../module/fdo-module.nix)
        (debug_ssh_access 2001)
      ];

      fdo.rendezvous-server.enable = true;
    };
    owner = {
      imports = [
        (import ./../module/fdo-module.nix)
        (debug_ssh_access 2002)
      ];

      fdo.owner-server = {
        enable = true;
        owner-key = keys.owner.key;
        device-ca-cert = keys.device-ca.cert;
      };
    };
    client = {
      imports = [
        (import ./../module/fdo-module.nix)
        (debug_ssh_access 2003)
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
