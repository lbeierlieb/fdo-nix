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
    };
    rendezvous-server = {
      enable = lib.mkEnableOption "rendezvous-server";
    };
    owner-server = {
      enable = lib.mkEnableOption "owner-server";
      owner-key = lib.mkOption { };
      device-ca-cert = lib.mkOption { };
    };
    client = {
      enable = lib.mkEnableOption "client";
    };
  };
  config =
    let
      manufacturer-config = lib.mkIf cfg.manufacturer-server.enable {
        environment.systemPackages = [
          (pkgs.callPackage ./../packages/go-fdo-server.nix { })
        ];
      };
      rendezvous-config = lib.mkIf cfg.rendezvous-server.enable {
        environment.systemPackages = [
          (pkgs.callPackage ./../packages/go-fdo-server.nix { })
        ];
      };
      owner-config = lib.mkIf cfg.owner-server.enable {
        environment.systemPackages = [
          (pkgs.callPackage ./../packages/go-fdo-server.nix { })
        ];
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
