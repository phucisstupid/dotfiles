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
        system.stateVersion = "26.05";
        nix.settings.experimental-features = [
          "nix-command"
          "flakes"
        ];
      };
      darwin.system.stateVersion = 7;
      homeManager = {
        home.stateVersion = "26.05";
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

    aspects.cloudflare-dns =
      let
        servers = [
          "1.1.1.1"
          "1.0.0.1"
          "2606:4700:4700::1111"
          "2606:4700:4700::1001"
        ];
      in
      {
        darwin.networking.dns = servers;
        nixos.networking.nameservers = servers;
      };

    schema.host.includes = [ den.batteries.user-aspects ];
    schema.user.classes = lib.mkDefault [ "homeManager" ];
  };
}
