{
  inputs,
  lib,
  ...
}:
{
  den.aspects.status-bar.sketchybar = {
    flake-file =
      { host, ... }:
      lib.mkIf (lib.hasSuffix "-darwin" host.system) {
        inputs.sketchybar-config = {
          url = "github:phucisstupid/sketchybar-config";
          flake = false;
        };
      };

    homeManager =
      { config, pkgs, ... }:
      lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
        home.packages = [ pkgs.sketchybar-app-font ];
        programs.sketchybar = {
          enable = true;
          configType = "lua";
          config = {
            source = "${inputs.sketchybar-config}";
            recursive = true;
          };
          extraPackages = [ pkgs.aerospace ];
        };
        xdg.configFile = {
          "sketchybar/helpers/spaces_util/icon_map.lua".source =
            "${pkgs.sketchybar-app-font}/lib/sketchybar-app-font/icon_map.lua";
          "sketchybar/settings.lua".text = ''
            return {
              bar_preset = "compact",
              window_manager = "aerospace",
              modules = {
                logo = false,
                brew = false,
              },
            }
          '';
        };

        programs.aerospace.settings = lib.mkIf config.programs.aerospace.enable {
          exec-on-workspace-change = [
            "/bin/sh"
            "-c"
            ''${lib.getExe pkgs.sketchybar} --trigger aerospace_workspace_change FOCUSED_WORKSPACE="$AEROSPACE_FOCUSED_WORKSPACE"''
          ];
          on-focus-changed = [
            "exec-and-forget ${lib.getExe pkgs.sketchybar} --trigger aerospace_focus_change"
          ];
          gaps.outer.top = 30;
        };
      };
  };
}
