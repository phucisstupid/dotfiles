{
  inputs,
  lib,
  den,
  ...
}:
{
  flake-file.inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    darwin = {
      url = "github:nix-darwin/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    catppuccin = {
      url = "github:catppuccin/nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  den = {
    default = {
      nixos.nix.settings.experimental-features = [
        "nix-command"
        "flakes"
      ];
      homeManager = {
        imports = [ inputs.catppuccin.homeModules.catppuccin ];
        catppuccin.enable = lib.mkDefault false;
        xdg.enable = true;
      };

      os.home-manager = {
        useUserPackages = true;
        useGlobalPkgs = true;
        backupFileExtension = "backup";
      };

      includes = with den.batteries; [
        define-user
        hostname
      ];
    };

    migrations.user-host-content.acknowledged = true;

    schema = {
      host.includes = [ den.batteries.user-aspects ];
      user = {
        classes = lib.mkDefault [ "homeManager" ];
        imports = [
          {
            options = {
              fullName = lib.mkOption {
                type = lib.types.str;
                description = "Display and VCS commit name for the user.";
              };
              email = lib.mkOption {
                type = lib.types.str;
                description = "VCS commit email address for the user.";
              };
            };
          }
        ];
      };
    };
  };
}
