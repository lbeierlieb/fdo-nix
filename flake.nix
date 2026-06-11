{
  description = "FDO for NixOS";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-unstable";
    dried-nix-flakes.url = "github:cyberus-technology/dried-nix-flakes";
  };

  outputs =
    inputs:
    (inputs.dried-nix-flakes.for inputs).exportOutputs (
      {
        self,
        nixpkgs,
        ...
      }:
      let
        pkgs = nixpkgs.legacyPackages;
      in

      {
        packages = {
          go-fdo-server = pkgs.callPackage ./packages/go-fdo-server.nix { };
          go-fdo-client = pkgs.callPackage ./packages/go-fdo-client.nix { };
        };
        nixosModules.fdo = import ./module/fdo-module.nix;
        checks = {
          fdo-check = import ./checks/fdo-check.nix pkgs;
        };
      }
    );
}
