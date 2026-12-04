{
  description = "Helium — The private, fast, and honest web browser";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };
  
  outputs =
    {
      self,
      nixpkgs,
      home-manager,
      ...
    }:
    let
      systems = [
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ];

      eachSystem =
        f:
        nixpkgs.lib.genAttrs systems (
          system:
          f {
            inherit system;
            inherit (nixpkgs) lib;
            pkgs = nixpkgs.legacyPackages.${system};
          }
        );
    in
    {
      nixosModules = {
        helium = import ./modules/platforms/nixos.nix { inherit self; };
        default = self.nixosModules.helium;
      };

      homeModules = {
        helium = import ./modules/platforms/home-manager.nix { inherit self; };
        default = self.homeModules.helium;
      };

      overlays = {
        helium = final: _prev: {
          helium = final.callPackage ./package.nix { };
        };
        default = self.overlays.helium;
      };

      packages = eachSystem (
        { pkgs, ... }:
        rec {
          helium = pkgs.callPackage ./package.nix { };
          default = helium;
        }
      );

      apps = eachSystem (
        { system, lib, ... }:
        rec {
          helium = {
            type = "app";
            program = lib.getExe self.packages.${system}.helium;
            meta.description = "Launch the Helium web browser";
          };
          default = helium;
        }
      );

      checks = eachSystem (
        {
          pkgs,
          system,
          lib,
          ...
        }:
        import ./tests {
          inherit
            pkgs
            system
            lib
            self
            home-manager
            ;
          isLinux = pkgs.stdenv.hostPlatform.isLinux;
          isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
          package = self.packages.${system}.helium;
        }
      );

      devShells = eachSystem (
        { pkgs, system, ... }:
        {
          default = pkgs.mkShell {
            packages = [
              self.packages.${system}.helium
              pkgs.nixfmt
              pkgs.python3
            ];
          };
        }
      );

      formatter = eachSystem ({ pkgs, ... }: pkgs.nixfmt);
    };
}
