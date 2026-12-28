{ den, lib, ... }:
{
  den.aspects.window-manager.hyprland = {
    includes = [
      (
        { host, ... }:
        {
          includes = lib.optional (lib.hasSuffix "-linux" host.system) den.aspects.app.vicinae;
        }
      )
    ];

    nixos.programs.hyprland.enable = true;

    homeManager =
      {
        config,
        lib,
        pkgs,
        user,
        ...
      }:
      let
        lua = lib.generators.mkLuaInline;
        hasCatppuccin = user.hasAspect den.aspects.appearance.catppuccin;
        catppuccinHyprland = hasCatppuccin && config.catppuccin.enable && config.catppuccin.hyprland.enable;
      in
      lib.mkIf pkgs.stdenv.hostPlatform.isLinux (
        {
          home.packages = [ pkgs.wl-clipboard ];
          services.hyprpolkitagent.enable = true;

          wayland.windowManager.hyprland = {
            enable = true;
            portalPackage = null;
            settings = {
              mod._var = "SUPER";

              window_rule = [
                {
                  match.class = "(Alacritty|kitty|com.mitchellh.ghostty|foot|org\\.codeberg\\.dnkl\\.foot|wezterm)";
                  tag = "+terminal";
                }
                {
                  name = "suppress-maximize-events";
                  match.class = ".*";
                  suppress_event = "maximize";
                }
                {
                  name = "fix-xwayland-drags";
                  match = {
                    class = "^$";
                    title = "^$";
                    xwayland = true;
                    float = true;
                    fullscreen = false;
                    pin = false;
                  };
                  no_focus = true;
                }
                {
                  name = "picture-in-picture";
                  match.title = "^Picture[- ]in[- ][Pp]icture$";
                  float = true;
                  pin = true;
                }
              ];

              config = {
                general = {
                  layout = "scrolling";
                  gaps_in = 0;
                  gaps_out = 0;
                }
                // lib.optionalAttrs catppuccinHyprland {
                  "col.active_border" = lua "colors.accent";
                  "col.inactive_border" = lua "colors.surface0";
                };
                decoration.shadow.enabled = false;
                misc = {
                  disable_hyprland_logo = true;
                  disable_splash_rendering = true;
                  focus_on_activate = true;
                }
                // lib.optionalAttrs catppuccinHyprland {
                  background_color = lua "colors.base";
                };
                input.touchpad.natural_scroll = true;
                xwayland.force_zero_scaling = true;
                scrolling = {
                  focus_fit_method = 1;
                  explicit_column_widths = "0.33333, 0.5, 0.66667";
                  wrap_focus = false;
                  wrap_swapcol = false;
                };
              };

              bind = import ./_bindings.nix { inherit config lib pkgs; };
            }
            // import ./_functions.nix lua;
          };
        }
        // lib.optionalAttrs hasCatppuccin {
          catppuccin.hyprtoolkit.enable = true;
        }
      );
  };
}
