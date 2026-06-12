{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.fdo;
in
{
  options.fdo = {
    manufacturer-server = {
      enable = lib.mkEnableOption "manufacturer-server";
      manufacturer-key = lib.mkOption { };
      device-ca-key = lib.mkOption { };
      device-ca-cert = lib.mkOption { };
      owner-cert = lib.mkOption { };
      rendezvous-server = {
        dns = lib.mkOption { };
        port = lib.mkOption { };
        protocol = lib.mkOption { }; # http https
      };
    };
    rendezvous-server = {
      enable = lib.mkEnableOption "rendezvous-server";
      device-ca-cert = lib.mkOption { };
    };
    owner-server = {
      enable = lib.mkEnableOption "owner-server";
      owner-key = lib.mkOption { };
      device-ca-cert = lib.mkOption { };
      redirect-info = {
        dns = lib.mkOption { };
        port = lib.mkOption { };
        protocol = lib.mkOption { };
      };
    };
    client = {
      enable = lib.mkEnableOption "client";
    };
  };
  config =
    let
      go-fdo-server = pkgs.callPackage ./../packages/go-fdo-server.nix { };
      go-fdo-server-exe = lib.getExe go-fdo-server;
      mkScript = script: lib.getExe (pkgs.writeShellScriptBin "name" script);
      manufacturer-config = lib.mkIf cfg.manufacturer-server.enable {
        systemd.services = {
          go-fdo-server-manufacturer = {
            wantedBy = [ "multi-user.target" ];
            serviceConfig.ExecStart = mkScript ''
              ${go-fdo-server-exe} \
                manufacturing 0.0.0.0:8038 \
                --db-dsn="file:/tmp/mf.db" \
                --manufacturing-key ${cfg.manufacturer-server.manufacturer-key} \
                --device-ca-cert ${cfg.manufacturer-server.device-ca-cert} \
                --device-ca-key ${cfg.manufacturer-server.device-ca-key} \
                --owner-cert ${cfg.manufacturer-server.owner-cert}
            '';
          };
          go-fdo-server-manufacturer-after-start-config = {
            wantedBy = [ "go-fdo-server-manufacturer.service" ];
            serviceConfig = {
              Type = "oneshot";
              ExecStart = mkScript ''
                until ${lib.getExe pkgs.curl} -fsS http://localhost:8038/health; do
                  ${pkgs.coreutils}/bin/sleep 1
                done
                ${lib.getExe pkgs.curl} \
                  -X POST 'http://localhost:8038/api/v1/rvinfo' \
                  -H 'Content-Type: text/plain' \
                  -d '[{"dns":"${cfg.manufacturer-server.rendezvous-server.dns}","device_port":"${builtins.toString cfg.manufacturer-server.rendezvous-server.port}","owner_port":"${builtins.toString cfg.manufacturer-server.rendezvous-server.port}","protocol":"${cfg.manufacturer-server.rendezvous-server.protocol}"}]'
              '';
            };
          };
        };
        networking.firewall.allowedTCPPorts = [ 8038 ];
      };
      rendezvous-config = lib.mkIf cfg.rendezvous-server.enable {
        systemd.services = {
          go-fdo-server-rendezvous = {
            wantedBy = [ "multi-user.target" ];
            serviceConfig.ExecStart = mkScript ''
              ${go-fdo-server-exe} rendezvous 0.0.0.0:8041 \
                --db-dsn="file:/tmp/rv.db"
            '';
          };
          go-fdo-server-rendezvous-after-start-config = {
            wantedBy = [ "go-fdo-server-rendezvous.service" ];
            serviceConfig = {
              Type = "oneshot";
              ExecStart = mkScript ''
                until ${lib.getExe pkgs.curl} -fsS http://localhost:8041/health; do
                  ${pkgs.coreutils}/bin/sleep 1
                done

                ${lib.getExe pkgs.curl} \
                  -X POST \
                  --header 'ContentType: application/x-pem-file' \
                  --data-binary @${cfg.rendezvous-server.device-ca-cert} \
                  localhost:8041/api/v1/device-ca
              '';
            };
          };
        };
        networking.firewall.allowedTCPPorts = [ 8041 ];
      };
      owner-config = lib.mkIf cfg.owner-server.enable {
        systemd.services = {
          go-fdo-server-owner = {
            wantedBy = [ "multi-user.target" ];
            serviceConfig.ExecStart = mkScript ''
              ${go-fdo-server-exe} owner 0.0.0.0:8043 \
                --db-dsn="file:/tmp/rv.db" \
                --device-ca-cert ${cfg.owner-server.device-ca-cert} \
                --owner-key ${cfg.owner-server.owner-key}
            '';
          };
          go-fdo-server-owner-after-start-config = {
            wantedBy = [ "go-fdo-server-owner.service" ];
            serviceConfig = {
              Type = "oneshot";
              ExecStart = mkScript ''
                until ${lib.getExe pkgs.curl} -fsS http://localhost:8043/health; do
                  ${pkgs.coreutils}/bin/sleep 1
                done

                ${lib.getExe pkgs.curl} \
                  -X POST \
                  'http://localhost:8043/api/v1/owner/redirect' \
                  -H 'Content-Type: text/plain' \
                  -d '[{"dns":"${cfg.owner-server.redirect-info.dns}","port":"${builtins.toString cfg.owner-server.redirect-info.port}","protocol":"${cfg.owner-server.redirect-info.protocol}"}]'
              '';
            };
          };
        };
        networking.firewall.allowedTCPPorts = [ 8043 ];
      };
      client-config = lib.mkIf cfg.client.enable {
        environment.systemPackages = [
          (pkgs.callPackage ./../packages/go-fdo-client.nix { })
        ];
      };
    in
    lib.mkMerge [
      manufacturer-config
      rendezvous-config
      owner-config
      client-config
    ];
}
