{
  inputs,
  lib,
  ...
}:
{
  flake-file.inputs.vicinae-extensions = {
    url = "github:vicinaehq/extensions";
    inputs = {
      nixpkgs.follows = "nixpkgs";
      systems.follows = "systems";
    };
  };

  den.aspects.app.vicinae.homeManager =
    { pkgs, ... }:
    let
      inherit (pkgs.stdenv.hostPlatform) isLinux system;
    in
    lib.mkIf isLinux {
      home.packages = [ pkgs.grimblast ];
      programs.vicinae = {
        enable = true;
        systemd.enable = true;
        settings.launcher_window.rounding = 0;
        extensions = with inputs.vicinae-extensions.packages.${system}; [
          hypr-keybinds
          nix
          power-profile
          vscrot
          wifi-commander
        ];
      };
    };
}
