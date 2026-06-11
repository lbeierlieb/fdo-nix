{
  stdenv,
  openssl,
}:
let
  drv = stdenv.mkDerivation {
    name = "fdo-example-keys";

    nativeBuildInputs = [ openssl ];

    dontUnpack = true;

    buildPhase = ''
      mkdir -p keys

      # Manufacturer EC key + self-signed cert
      openssl ecparam \
        -name prime256v1 \
        -genkey \
        -out keys/manufacturer_key.der \
        -outform der
      openssl req \
        -x509 \
        -key keys/manufacturer_key.der \
        -keyform der \
        -out keys/manufacturer_cert.pem \
        -days 365 \
        -subj "/C=US/O=Example/CN=Manufacturer"

      # Device CA EC key + self-signed cert
      openssl ecparam \
        -name prime256v1 \
        -genkey \
        -out keys/device_ca_key.der \
        -outform der
      openssl req \
        -x509 \
        -key keys/device_ca_key.der \
        -keyform der \
        -out keys/device_ca_cert.pem \
        -days 365 \
        -subj "/C=US/O=Example/CN=Device"

      # Owner EC key + self-signed cert
      openssl ecparam \
        -name prime256v1 \
        -genkey \
        -out keys/owner_key.der \
        -outform der
      openssl req \
        -x509 \
        -key keys/owner_key.der \
        -keyform der \
        -out keys/owner_cert.pem \
        -days 365 \
        -subj "/C=US/O=Example/CN=Owner"
    '';

    installPhase = ''
      cp -r keys $out
    '';
  };
in
{
  manufacturer = {
    key = "${drv}/manufacturer_key.der";
    cert = "${drv}/manufacturer_cert.pem";
  };
  device-ca = {
    key = "${drv}/device_ca_key.der";
    cert = "${drv}/device_ca_cert.pem";
  };
  owner = {
    key = "${drv}/owner_key.der";
    cert = "${drv}/owner_cert.pem";
  };
}
