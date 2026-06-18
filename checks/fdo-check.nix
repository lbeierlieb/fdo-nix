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
        rendezvous-server = {
          dns = "rendezvous";
          port = 8080;
          protocol = "http";
        };
      };
    };
    rendezvous = {
      imports = [
        (import ./../module/fdo-module.nix)
        (debug_ssh_access 2001)
      ];

      fdo.rendezvous-server = {
        enable = true;
        device-ca-cert = keys.device-ca.cert;
      };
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
        redirect-info = {
          dns = "owner";
          protocol = "http";
        };
        onboard-payload = pkgs.writeTextFile {
          name = "onboard-payload";
          text = "address of cloud management service";
        };
      };
    };
    client = {
      virtualisation.tpm.enable = true;

      imports = [
        (import ./../module/fdo-module.nix)
        (debug_ssh_access 2003)
      ];

      fdo.client = {
        enable = true;
        credential-path = "/var/cred.bin";
        manufacturer-server = {
          dns = "manufacturer";
          port = 8080;
          protocol = "http";
        };
      };
    };
  };
  testScript = ''
    # Start server infrastructure
    manufacturer.start()
    owner.start()
    rendezvous.start()

    # wait until manufacturer has installed the rvinfo
    manufacturer.wait_until_succeeds("curl -X GET 'http://manufacturer:8080/api/v1/rvinfo' | grep rendezvous")
    # wait until owner has installed redirect information
    owner.wait_until_succeeds("curl -f -X GET 'http://owner:8080/api/v1/owner/redirect'")
    # wait until rendezvous server has installed the device ca cert
    rendezvous.wait_until_succeeds("curl -X GET 'http://rendezvous:8080/api/v1/device-ca' | grep CERTIFICATE")


    # Device flow

    # boot device at the manufacturer--creates device identity (and OV at the manufacturer server)
    client.start()
    # confirm by seeing the credential
    client.wait_until_succeeds("go-fdo-client print --tpm /dev/tpm0")
    # extract GUID; needed to retrieve OV later
    guid = client.succeed("go-fdo-client print --tpm /dev/tpm0 | grep -oE '[0-9a-fA-F]{32}' | head -n1").strip()
    # turn off client (and ship to customer)
    client.shutdown()

    # extract OV from manufacturer server
    manufacturer.succeed(f"curl -f -v 'http://manufacturer:8080/api/v1/vouchers/{guid}' > /tmp/ownervoucher")
    # and send OV to owner (also triggers TO0)
    manufacturer.succeed("curl -f -X POST 'http://owner:8080/api/v1/owner/vouchers' --data-binary @/tmp/ownervoucher")

    # boot device at the customer. Performs TO1 and TO2
    client.start()
    # check that onboarding succeeded
    client.wait_until_succeeds("journalctl -u go-fdo-client.service | grep 'FIDO Device Onboard Complete'")
    client.succeed("grep 'address of cloud management service' /var/onboard-payload")
  '';
}
