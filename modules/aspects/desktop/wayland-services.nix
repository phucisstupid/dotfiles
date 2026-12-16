{
  den.aspects.desktop = {
    hyprsunset.homeManager =
      { lib, pkgs, ... }:
      lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
        services.hyprsunset = {
          enable = true;
          settings.profile = [
            {
              time = "7:30";
              identity = true;
            }
            {
              time = "21:00";
              temperature = 4500;
              gamma = 0.9;
            }
          ];
        };
      };

    hyprpaper.homeManager =
      { lib, pkgs, ... }:
      lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
        services.hyprpaper = {
          enable = true;
          settings.splash = false;
        };
      };

    udiskie = {
      nixos.services.udisks2.enable = true;

      homeManager =
        {
          config,
          lib,
          pkgs,
          ...
        }:
        lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
          services.udiskie = {
            enable = true;
            tray = if config.programs.ashell.enable then "auto" else "never";
            notify = config.programs.ashell.enable;
          };
          xsession.preferStatusNotifierItems = lib.mkIf config.programs.ashell.enable true;
        };
    };
  };
}
