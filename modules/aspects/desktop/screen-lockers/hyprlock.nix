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
        dpmsCmd = action: "hyprctl dispatch 'hl.dsp.dpms({ action = \"${action}\" })'";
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
                text = ''cmd[update:1000] echo "$(date +"%H:%M")"'';
                color = lib.mkIf themed "$text";
                font_family = lib.mkOptionDefault "Maple Mono NF";
                font_size = 96;
                position = "0, 180";
                halign = "center";
                valign = "center";
              };

              input-field = {
                size = "650, 100";

                inner_color = lib.mkIf themed "$surface0";
                outer_color = lib.mkIf themed "$accent";

                font_family = lib.mkOptionDefault "Maple Mono NF";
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
                lock_cmd = "pidof hyprlock || hyprlock";
                before_sleep_cmd = lockSession;
                after_sleep_cmd = dpmsCmd "enable";
                inhibit_sleep = 3;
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
                {
                  timeout = 330;
                  on-timeout = dpmsCmd "disable";
                  on-resume = "${dpmsCmd "enable"} && ${brightnessctl} -r";
                }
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
