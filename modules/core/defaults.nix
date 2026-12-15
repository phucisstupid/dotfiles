{
  lib,
  den,
  ...
}:
let
  homeManagerInput = {
    url = "github:nix-community/home-manager";
    inputs.nixpkgs.follows = "nixpkgs";
  };
in
{
  flake-file.inputs.nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

  den = {
    default = {
      nixos = {
        system.stateVersion = "26.11";
        nix.settings.experimental-features = [
          "nix-command"
          "flakes"
        ];
      };
      darwin.system.stateVersion = 7;
      homeManager = {
        home.stateVersion = "26.11";
        xdg.enable = true;
      };

      os.home-manager = {
        useUserPackages = true;
        useGlobalPkgs = true;
        backupFileExtension = "backup";
        overwriteBackup = true;
      };

      includes = with den.batteries; [
        define-user
        hostname
      ];
    };

    migrations.user-host-content.acknowledged = true;

    schema = {
      host.includes = [
        den.batteries.user-aspects
        (
          { host, ... }:
          lib.optionalAttrs (host.class == "darwin") {
            flake-file.inputs.darwin = {
              url = "github:nix-darwin/nix-darwin";
              inputs.nixpkgs.follows = "nixpkgs";
            };
          }
        )
      ];
      user = {
        classes = lib.mkDefault [ "homeManager" ];
        includes = [
          (
            { user, ... }:
            lib.optionalAttrs (builtins.elem "homeManager" user.classes) {
              flake-file.inputs.home-manager = homeManagerInput;
            }
          )
        ];
      };
      home.includes = [
        (
          { home, ... }:
          lib.optionalAttrs (home.class == "homeManager") {
            flake-file.inputs.home-manager = homeManagerInput;
          }
        )
      ];
    };
  };
}
