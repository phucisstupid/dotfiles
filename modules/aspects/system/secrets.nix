{ inputs, lib, ... }:
let
  systemPackages = {
    key = "dotfiles.secrets.system-packages";
    _file = ./secrets.nix;
    imports = [
      (
        { pkgs, ... }:
        {
          environment.systemPackages = with pkgs; [
            age
            sops
          ];
        }
      )
    ];
  };

  homeManagerModule = {
    key = "dotfiles.secrets.home-manager";
    _file = ./secrets.nix;
    imports = [
      inputs.sops-nix.homeManagerModules.sops
      (
        { config, pkgs, ... }:
        {
          home.packages = with pkgs; [
            age
            sops
          ];

          sops.age.keyFile = lib.mkDefault "${config.xdg.configHome}/sops/age/keys.txt";
        }
      )
    ];
  };
in
{
  flake-file.inputs.sops-nix = {
    url = "github:Mic92/sops-nix";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  den.aspects.secrets = {
    nixos = {
      key = "dotfiles.secrets.nixos";
      _file = ./secrets.nix;
      imports = [
        inputs.sops-nix.nixosModules.sops
        systemPackages
        {
          services.openssh.generateHostKeys = lib.mkDefault true;
        }
      ];
    };

    darwin = {
      key = "dotfiles.secrets.darwin";
      _file = ./secrets.nix;
      imports = [
        inputs.sops-nix.darwinModules.sops
        systemPackages
      ];
    };

    homeManager = homeManagerModule;
    provides.to-users.homeManager = homeManagerModule;
  };
}
