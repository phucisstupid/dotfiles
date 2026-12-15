{
  inputs,
  lib,
  ...
}:
{
  den.aspects.app.vicinae = {
    flake-file =
      { host, ... }:
      lib.mkIf (lib.hasSuffix "-linux" host.system) {
        inputs.vicinae-extensions = {
          url = "github:vicinaehq/extensions";
          inputs.nixpkgs.follows = "nixpkgs";
          inputs.systems.follows = "systems";
        };
      };

    homeManager =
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
  };
}
