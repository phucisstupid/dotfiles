{ lib, ... }:
{
  den.aspects.window-manager.niri = {
    nixos.programs.niri.enable = true;

    homeManager =
      { config, pkgs, ... }:
      let
        noctalia = lib.getExe pkgs.noctalia;
        noctaliaCommand = action: "${noctalia} msg ${action}";
        terminal = config.home.sessionVariables.TERMINAL or (lib.getExe pkgs.ghostty);
        browser = config.home.sessionVariables.BROWSER or (lib.getExe pkgs.chromium);
        hasPointerCursor = config.home.pointerCursor.enable or false;
        cursorTheme = if hasPointerCursor then config.home.pointerCursor.name else "capitaine-cursors";
        titledBind = title: action: action // { _props.hotkey-overlay-title = title; };
        noctaliaBind = title: action: titledBind title { spawn-sh = noctaliaCommand action; };
        wheelBind = action: {
          _props.cooldown-ms = 150;
          ${action} = { };
        };
      in
      lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
        home.packages = [ pkgs.wl-clipboard ] ++ lib.optional (!hasPointerCursor) pkgs.capitaine-cursors;

        wayland.windowManager.niri = {
          enable = true;
          portalPackage = null;
          settings = {
            # Miscellaneous
            prefer-no-csd = { };
            screenshot-path = null;
            spawn-at-startup = noctalia;

            environment = {
              ELECTRON_OZONE_PLATFORM_HINT = "auto";
              QT_QPA_PLATFORM = "wayland";
              QT_QPA_PLATFORMTHEME = "gtk3";
              QT_WAYLAND_DISABLE_WINDOWDECORATION = "1";
              XDG_CURRENT_DESKTOP = "niri";
              XDG_SESSION_TYPE = "wayland";
            };

            cursor.xcursor-theme = cursorTheme;

            blur = {
              passes = 2;
              noise = 0.03;
              saturation = 1.0;
            };

            debug.honor-xdg-activation-with-invalid-serial = { };
            hotkey-overlay.skip-at-startup = { };

            # Input Configuration
            input = {
              keyboard.numlock = { };
              touchpad = {
                tap = { };
                natural-scroll = { };
              };
              focus-follows-mouse = { };
              workspace-auto-back-and-forth = { };
            };

            # Layout Configuration
            layout = {
              background-color = "transparent";
              preset-column-widths._children = [
                { proportion = 0.33333; }
                { proportion = 0.5; }
                { proportion = 0.66667; }
              ];
            };

            # Keybindings
            binds = {
              # noctalia-shell keybinds
              "Mod+Shift+Escape".show-hotkey-overlay = { };

              # Applications
              "Mod+Return" = titledBind "Open Terminal" { spawn = terminal; };
              "Mod+B" = titledBind "Open Browser" { spawn = browser; };

              # Noctalia
              "Mod+Shift+Return" =
                noctaliaBind "Open Wallpaper Selector: noctalia wallpaper toggle" "panel-toggle wallpaper";
              "Mod+S" = noctaliaBind "Open Control Center" "panel-toggle control-center";
              "Mod+Shift+S" = noctaliaBind "Open Settings: noctalia settings" "settings-toggle";
              "Mod+Ctrl+Return" = noctaliaBind "Open App Launcher: noctalia launcher" "panel-toggle launcher";
              "Mod+Alt+L" = noctaliaBind "Lock Screen" "session lock";
              "Mod+Shift+Q" = noctaliaBind "Session Menu" "panel-toggle session";
              "Mod+E" = titledBind "File Manager: Nautilus" { spawn = lib.getExe pkgs.nautilus; };

              # Window Movement and Focus
              "Mod+Q".close-window = { };

              "Mod+Left".focus-column-left = { };
              "Mod+H".focus-column-left = { };
              "Mod+Right".focus-column-right = { };
              "Mod+L".focus-column-right = { };
              "Mod+Up".focus-window-up = { };
              "Mod+K".focus-window-up = { };
              "Mod+Down".focus-window-down = { };
              "Mod+J".focus-window-down = { };

              "Mod+Ctrl+Left".move-column-left = { };
              "Mod+Ctrl+H".move-column-left = { };
              "Mod+Ctrl+Right".move-column-right = { };
              "Mod+Ctrl+L".move-column-right = { };
              "Mod+Ctrl+Up".move-window-up = { };
              "Mod+Ctrl+K".move-window-up = { };
              "Mod+Ctrl+Down".move-window-down = { };
              "Mod+Ctrl+J".move-window-down = { };

              "Mod+Home".focus-column-first = { };
              "Mod+End".focus-column-last = { };
              "Mod+Ctrl+Home".move-column-to-first = { };
              "Mod+Ctrl+End".move-column-to-last = { };

              "Mod+Shift+Left".focus-monitor-left = { };
              "Mod+Shift+Right".focus-monitor-right = { };
              "Mod+Shift+Up".focus-monitor-up = { };
              "Mod+Shift+Down".focus-monitor-down = { };

              "Mod+Shift+Ctrl+Left".move-column-to-monitor-left = { };
              "Mod+Shift+Ctrl+Right".move-column-to-monitor-right = { };
              "Mod+Shift+Ctrl+Up".move-column-to-monitor-up = { };
              "Mod+Shift+Ctrl+Down".move-column-to-monitor-down = { };
              "Mod+Shift+V".switch-focus-between-floating-and-tiling = { };

              "Mod+BracketLeft".consume-or-expel-window-left = { };
              "Mod+BracketRight".consume-or-expel-window-right = { };

              "Mod+Comma".consume-window-into-column = { };
              "Mod+Period".expel-window-from-column = { };

              "Mod+R".switch-preset-column-width = { };
              "Mod+Shift+R".switch-preset-column-width-back = { };

              "Mod+Ctrl+Shift+R".switch-preset-window-height = { };
              "Mod+Ctrl+R".reset-window-height = { };

              # Workspace Switching
              "Mod+WheelScrollDown" = wheelBind "focus-workspace-down";
              "Mod+WheelScrollUp" = wheelBind "focus-workspace-up";
              "Mod+Ctrl+WheelScrollDown" = wheelBind "move-column-to-workspace-down";
              "Mod+Ctrl+WheelScrollUp" = wheelBind "move-column-to-workspace-up";

              "Mod+WheelScrollRight".focus-column-right = { };
              "Mod+WheelScrollLeft".focus-column-left = { };
              "Mod+Ctrl+WheelScrollRight".move-column-right = { };
              "Mod+Ctrl+WheelScrollLeft".move-column-left = { };

              "Mod+Shift+WheelScrollDown".focus-column-right = { };
              "Mod+Shift+WheelScrollUp".focus-column-left = { };
              "Mod+Ctrl+Shift+WheelScrollDown".move-column-right = { };
              "Mod+Ctrl+Shift+WheelScrollUp".move-column-left = { };

              "Mod+Tab".focus-workspace-previous = { };

              # Layout Controls
              "Mod+Ctrl+F".expand-column-to-available-width = { };
              "Mod+C".center-column = { };
              "Mod+Ctrl+C".center-visible-columns = { };
              "Mod+Minus".set-column-width = "-10%";
              "Mod+Equal".set-column-width = "+10%";
              "Mod+Shift+Minus".set-window-height = "-10%";
              "Mod+Shift+Equal".set-window-height = "+10%";

              # Modes
              "Mod+T".toggle-window-floating = { };
              "Mod+F".maximize-column = { };
              "Mod+Shift+F".fullscreen-window = { };
              "Mod+W".toggle-column-tabbed-display = { };
              "Mod+M".maximize-window-to-edges = { };

              # Screenshots
              "Ctrl+Shift+1".screenshot = { };
              "Ctrl+Shift+2".screenshot-screen = { };
              "Ctrl+Shift+3".screenshot-window = { };

              # Emergency Escape Key
              "Mod+Escape" = {
                _props.allow-inhibiting = false;
                toggle-keyboard-shortcuts-inhibit = { };
              };

              # Exit / Power
              "Ctrl+Alt+Delete".quit = { };
              "Mod+Shift+P".power-off-monitors = { };
              "Mod+O" = {
                _props.repeat = false;
                toggle-overview = { };
              };
            }
            //
              lib.mapAttrs
                (_: action: {
                  _props.allow-when-locked = true;
                  spawn-sh = noctaliaCommand action;
                })
                {
                  # Media Controls
                  XF86AudioRaiseVolume = "volume-up";
                  XF86AudioLowerVolume = "volume-down";
                  XF86AudioMute = "volume-mute";
                  XF86AudioMicMute = "mic-mute";
                  XF86AudioNext = "media next";
                  XF86AudioPrev = "media previous";
                  XF86AudioPlay = "media toggle";
                  XF86AudioPause = "media toggle";

                  # Brightness Controls
                  XF86MonBrightnessUp = "brightness-up";
                  XF86MonBrightnessDown = "brightness-down";
                }
            // builtins.listToAttrs (
              builtins.concatMap (n: [
                (lib.nameValuePair "Mod+${toString n}" { focus-workspace = n; })
                (lib.nameValuePair "Mod+Shift+${toString n}" { move-column-to-workspace = n; })
              ]) (lib.range 1 9)
            );

            # Window & Layer Rules
            _children =
              map (window-rule: { inherit window-rule; }) [
                {
                  geometry-corner-radius = 20;
                  clip-to-geometry = true;
                }
                {
                  background-effect = {
                    blur = true;
                    xray = false;
                  };
                }
                {
                  match._props.app-id = "dev.noctalia.Noctalia";
                  open-floating = true;
                  default-column-width.fixed = 1080;
                  default-window-height.fixed = 920;
                }
                {
                  match._props.app-id = "steam";
                  exclude._props.title = "^[Ss]team$";
                  open-floating = true;
                }
                {
                  match._props = {
                    app-id = "steam";
                    title = "^notificationtoasts_\\d+_desktop$";
                  };
                  default-floating-position._props = {
                    x = 10;
                    y = 10;
                    relative-to = "bottom-right";
                  };
                  open-focused = false;
                }
              ]
              ++ map (layer-rule: { inherit layer-rule; }) [
                {
                  match._props.namespace = "^noctalia-wallpaper";
                  place-within-backdrop = true;
                }
                {
                  match._props.namespace = "^noctalia-(bar-[^\"]+|notification|dock|panel|attached-panel|osd)$";
                  background-effect.xray = false;
                }
              ];
          };
        };
      };
  };
}
