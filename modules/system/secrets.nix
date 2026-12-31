{
  den,
  inputs,
  lib,
  ...
}:
let
  tools = pkgs: [
    pkgs.age
    pkgs.sops
  ];
in
{
  flake-file.inputs.sops-nix = {
    url = "github:Mic92/sops-nix";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  den.aspects.secrets = {
    os = { pkgs, ... }: { environment.systemPackages = tools pkgs; };

    nixos = {
      imports = [ inputs.sops-nix.nixosModules.sops ];
      services.openssh.generateHostKeys = lib.mkDefault true;
    };
    darwin.imports = [ inputs.sops-nix.darwinModules.sops ];

    includes = [ den.aspects.secrets.home ];
    provides.to-users.includes = [ den.aspects.secrets.home ];
    home.homeManager = { config, pkgs, ... }: {
      imports = [ inputs.sops-nix.homeManagerModules.sops ];
      home.packages = tools pkgs;
      sops.age.keyFile = lib.mkDefault "${config.xdg.configHome}/sops/age/keys.txt";
    };
  };
}
