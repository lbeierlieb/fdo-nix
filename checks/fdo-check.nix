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
    # https://github.com/fido-device-onboard/go-fdo-server/blob/8cb60435d9cb2a284852d6e81512e4f023c3bf5c/docs/user-guide/quick-start.md
    start_all()

    manufacturer.wait_for_unit("go-fdo-server-manufacturer")
    rendezvous.wait_for_unit("go-fdo-server-rendezvous")
    owner.wait_for_unit("go-fdo-server-owner")
    client.succeed("go-fdo-client --help")

    client.wait_until_succeeds("ping -c 1 manufacturer")
    client.wait_until_succeeds("ping -c 1 rendezvous")
    client.wait_until_succeeds("ping -c 1 owner")
    client.wait_until_succeeds("ping -c 1 client")

    client.succeed("curl -fsS http://manufacturer:8038/health")
    client.succeed("curl -fsS http://rendezvous:8041/health")
    client.succeed("curl -fsS http://owner:8043/health")

    # Preparations

    # tell manufacturer where RV is, so it can tell devices during initialization
    manufacturer.succeed("curl -f -X POST 'http://manufacturer:8038/api/v1/rvinfo' -H 'Content-Type: text/plain' -d '[{\"dns\":\"rendezvous\",\"device_port\":\"8041\",\"owner_port\":\"8041\",\"protocol\":\"http\",\"ip\":\"192.168.1.4\"}]'")
    # tell owner server what owner address it should use in RV blobs
    owner.succeed("curl -f -X POST 'http://owner:8043/api/v1/owner/redirect' -H 'Content-Type: text/plain' -d '[{\"dns\":\"owner\",\"port\":\"8043\",\"protocol\":\"http\",\"ip\":\"192.168.1.3\"}]'")
    # tell device CA to rendezvous server (otherwise TO0 fails; not documented in the quick-start guide)
    rendezvous.succeed("curl -f -X POST --header 'ContentType: application/x-pem-file' --data-binary @${keys.device-ca.cert} rendezvous:8041/api/v1/device-ca")

    # Device flow

    # create device identity (and OV at the manufacturer server)
    client.succeed("go-fdo-client device-init 'http://manufacturer:8038' --device-info gotest --key ec256 --debug --blob /tmp/cred.bin")
    guid = client.succeed("go-fdo-client print --blob /tmp/cred.bin | grep -oE '[0-9a-fA-F]{32}' | head -n1").strip()
    # extract OV
    manufacturer.succeed(f"curl -f -v 'http://manufacturer:8038/api/v1/vouchers/{guid}' > /tmp/ownervoucher")
    # upload OV to owner (triggers TO0)
    manufacturer.succeed("curl -f -X POST 'http://owner:8043/api/v1/owner/vouchers' --data-binary @/tmp/ownervoucher")
    # onboard
    client.wait_until_succeeds("go-fdo-client onboard --key ec256 --kex ECDH256 --debug --blob /tmp/cred.bin")
  '';
}
