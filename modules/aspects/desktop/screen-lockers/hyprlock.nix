{
  den.aspects.screen-locker.hyprlock = {
    nixos.security.pam.services.hyprlock = { };

    homeManager =
      {
        config,
        lib,
        options,
        pkgs,
        ...
      }:
      let
        brightnessctl = lib.getExe pkgs.brightnessctl;
        pidof = lib.getExe' pkgs.procps "pidof";
        hyprlock = lib.getExe (
          if config.programs.hyprlock.package != null then config.programs.hyprlock.package else pkgs.hyprlock
        );
        hyprlandEnabled = config.wayland.windowManager.hyprland.enable;
        niriEnabled = config.wayland.windowManager.niri.enable;
        hyprctl = lib.getExe' (
          if config.wayland.windowManager.hyprland.package != null then
            config.wayland.windowManager.hyprland.package
          else
            pkgs.hyprland
        ) "hyprctl";
        niri = lib.getExe (
          if config.wayland.windowManager.niri.package != null then
            config.wayland.windowManager.niri.package
          else
            pkgs.niri
        );
        dpmsCmd =
          action:
          let
            hyprCmd = "${hyprctl} dispatch 'hl.dsp.dpms({ action = \"${action}\" })'";
            niriAction = if action == "enable" then "power-on-monitors" else "power-off-monitors";
            niriCmd = "${niri} msg action ${niriAction}";
          in
          if hyprlandEnabled && niriEnabled then
            ''if [ -n "''${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then ${hyprCmd}; elif [ -n "''${NIRI_SOCKET:-}" ]; then ${niriCmd}; fi''
          else if hyprlandEnabled then
            hyprCmd
          else if niriEnabled then
            niriCmd
          else
            null;
        dpmsEnable = dpmsCmd "enable";
        dpmsDisable = dpmsCmd "disable";
        fontFamily =
          let
            mono = config.fonts.fontconfig.defaultFonts.monospace;
          in
          if mono != [ ] then lib.head mono else "monospace";
        lockSession = "loginctl lock-session";
        themed = (config.catppuccin.enable or false) && (config.catppuccin.hyprlock.enable or false);
      in
      lib.mkIf pkgs.stdenv.hostPlatform.isLinux (
        {
          programs.ashell.settings.settings.lock_cmd =
            lib.mkIf config.programs.ashell.enable "${lib.getExe pkgs.playerctl} --all-players pause; ${lockSession}";

          programs.hyprlock = {
            enable = true;
            settings = {
              general = {
                hide_cursor = true;
                ignore_empty_input = true;
              };
              animations.enabled = false;

              background = {
                color = lib.mkIf themed "$base";
                path = "screenshot";
                blur_passes = 3;
              };

              label = {
                text = "$TIME";
                color = lib.mkIf themed "$text";
                font_family = lib.mkOptionDefault fontFamily;
                font_size = 96;
                position = "0, 180";
                halign = "center";
                valign = "center";
              };

              input-field = {
                size = "650, 100";

                inner_color = lib.mkIf themed "$surface0";
                outer_color = lib.mkIf themed "$accent";

                font_family = lib.mkOptionDefault fontFamily;
                font_color = lib.mkIf themed "$text";

                placeholder_text = "Enter Password";
                check_color = lib.mkIf themed "$accent";
                fail_color = lib.mkIf themed "$red";
                fail_text = "<i>$FAIL ($ATTEMPTS)</i>";
                capslock_color = lib.mkIf themed "$yellow";

                rounding = 0;
                fade_on_empty = false;
              };
            };
          };

          services.hypridle = {
            enable = true;
            settings = {
              general = {
                lock_cmd = "${pidof} hyprlock || ${hyprlock}";
                before_sleep_cmd = lockSession;
                inhibit_sleep = 3;
              }
              // lib.optionalAttrs (dpmsEnable != null) {
                after_sleep_cmd = dpmsEnable;
              };

              listener = [
                {
                  timeout = 150;
                  on-timeout = "${brightnessctl} -s set 10";
                  on-resume = "${brightnessctl} -r";
                }
                {
                  timeout = 150;
                  on-timeout = "${brightnessctl} -sd '*::kbd_backlight' set 0";
                  on-resume = "${brightnessctl} -rd '*::kbd_backlight'";
                }
                {
                  timeout = 300;
                  on-timeout = lockSession;
                }
              ]
              ++ lib.optional (dpmsDisable != null) {
                timeout = 330;
                on-timeout = dpmsDisable;
                on-resume = "${dpmsEnable} && ${brightnessctl} -r";
              }
              ++ [
                {
                  timeout = 1800;
                  on-timeout = "systemctl suspend";
                }
              ];
            };
          };
        }
        // lib.optionalAttrs (options ? catppuccin.hyprlock.useDefaultConfig) {
          catppuccin.hyprlock.useDefaultConfig = false;
        }
      );
  };
}
