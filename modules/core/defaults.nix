{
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
  };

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

    schema.host.includes = [ den.batteries.user-aspects ];
    schema.user = {
      classes = lib.mkDefault [ "homeManager" ];
      includes = [ den.batteries.inputs' ];
    };
  };
}
