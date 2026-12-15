{ den, lib, ... }: {
  den.aspects.status-bar.ashell = {
    includes = [
      ({ host, ... }: {
        includes = lib.optional (lib.hasSuffix "-linux" host.system) den.aspects.app.vicinae;
      })
    ];

    homeManager =
      { config, pkgs, ... }:
      let
        terminal = config.home.sessionVariables.TERMINAL or (lib.getExe pkgs.ghostty);
      in
      lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
        programs.ashell = {
          enable = true;
          systemd.enable = true;
          settings = {
            layer = "Top";
            enable_esc_key = true;

            modules = {
              left = [
                "appLauncher"
                "Workspaces"
              ];
              center = [
                "Tempo"
                "Privacy"
                "Notifications"
              ];
              right = [
                "Tray"
                "SystemInfo"
                "Settings"
              ];
            };

            CustomModule = [
              {
                name = "appLauncher";
                icon = "󰣇";
                command = "${lib.getExe config.programs.vicinae.package} toggle";
                on_right_click = terminal;
              }
            ];

            workspaces = {
              visibility_mode = "MonitorSpecific";
              enable_workspace_filling = true;
              max_workspaces = 5;
            };

            tempo = rec {
              clock_format = "%A %H:%M";
              formats = [
                clock_format
                "%d %B W%V %Y"
              ];
            };

            system_info.indicators = [
              "Cpu"
              "Memory"
            ];

            settings = {
              indicators = [
                "IdleInhibitor"
                "Bluetooth"
                "Network"
                "Audio"
                "Battery"
              ];
              battery_format = "Icon";
            };

            osd = {
              enabled = true;
              show_volume_percentage = true;
              show_brightness_percentage = true;
            };

            appearance.bar = {
              surface = "solid";
              padding = [
                "none"
                "xs"
              ];
            };
          };
        };
      };
  };
}
