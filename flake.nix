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
        devShells.interactive-test-ssh = pkgs.mkShell {
          shellHook = ''
            alias ssh-manufacturer=ssh\ -p\ 2000\ root@localhost\ -o\ UserKnownHostsFile=/dev/null\ -o\ StrictHostKeyChecking=no
            alias ssh-rendezvous=ssh\ -p\ 2001\ root@localhost\ -o\ UserKnownHostsFile=/dev/null\ -o\ StrictHostKeyChecking=no
            alias ssh-owner=ssh\ -p\ 2002\ root@localhost\ -o\ UserKnownHostsFile=/dev/null\ -o\ StrictHostKeyChecking=no
            alias ssh-client=ssh\ -p\ 2003\ root@localhost\ -o\ UserKnownHostsFile=/dev/null\ -o\ StrictHostKeyChecking=no
          '';
        };
      }
    );
}
