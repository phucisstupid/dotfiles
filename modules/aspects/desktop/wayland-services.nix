{ den, ... }:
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

    automount = {
      nixos.services.udisks2.enable = true;

      homeManager =
        {
          config,
          lib,
          pkgs,
          user,
          ...
        }:
        let
          notify = user.hasAspect den.aspects.status-bar;
          runtimePath = lib.makeBinPath (
            [
              pkgs.coreutils
              pkgs.systemd
              pkgs.udisks
              pkgs.util-linux
            ]
            ++ lib.optional notify pkgs.libnotify
          );
        in
        lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
          systemd.user.services.automount = {
            Unit = {
              Description = "Lightweight removable media automounter";
              After = [
                "graphical-session.target"
              ]
              ++ lib.optional (notify && config.systemd.user.services ? ashell) "ashell.service";
              PartOf = [ "graphical-session.target" ];
            };

            Service = {
              ExecStart = "${lib.getExe pkgs.dash} ${./_automount.sh}";
              Environment = [
                "PATH=${runtimePath}"
                "AUTOMOUNT_NOTIFY=${if notify then "1" else "0"}"
              ];
              Restart = "on-failure";
              RestartSec = 3;
            };

            Install.WantedBy = [ "graphical-session.target" ];
          };
        };
    };
  };
}
