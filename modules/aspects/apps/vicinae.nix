{
  inputs,
  lib,
  ...
}:
{
  flake-file.inputs.vicinae-extensions = {
    url = "github:vicinaehq/extensions";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  den.aspects.app.vicinae.homeManager =
    { pkgs, ... }:
    let
      inherit (pkgs.stdenv.hostPlatform) isLinux system;
    in
    {
      home.packages = lib.optional isLinux pkgs.grimblast;
      programs.vicinae = {
        enable = true;
      }
      // lib.optionalAttrs isLinux {
        systemd.enable = true;
        settings.launcher_window.rounding = 0;
        extensions = with inputs.vicinae-extensions.packages.${system}; [
          wifi-commander
          vscrot
        ];
      };
    };
}
