{ lib, ... }:
{
  flake-file.inputs.vicinae-extensions = {
    url = "github:vicinaehq/extensions";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  den.aspects.app.vicinae =
    { host, ... }:
    lib.optionalAttrs (lib.hasSuffix "-linux" host.system) {
      homeManager = { inputs', pkgs, ... }: {
        home.packages = [ pkgs.grimblast ];
        programs.vicinae = {
          enable = true;
          systemd.enable = true;
          settings.launcher_window.rounding = 0;
          extensions = with inputs'.vicinae-extensions.packages; [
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
