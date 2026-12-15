{ inputs, lib, ... }:
let
  palettes = import ./_palette.nix;
in
{
  flake-file.inputs.catppuccin = {
    url = "github:catppuccin/nix";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  den.aspects.appearance.theme =
    {
      name,
      flavor,
      accent,
    }:
    let
      colors = palettes.${flavor};
      accentHex = colors.${accent};
      stripHash = lib.removePrefix "#";
      argb = hex: "0xff${stripHash hex}";
      isLight = flavor == "latte";

      themes.catppuccin = {
        nixos =
          { config, ... }:
          {
            # TODO: Switch Limine and TTY to upstream catppuccin/nix modules once
            # IFD is eliminated (catppuccin/nix#392; tty/skim PR: catppuccin/nix#1089).
            boot.loader.limine.style = lib.mkIf config.boot.loader.limine.enable {
              wallpapers = lib.mkDefault [ ];
              backdrop = lib.mkDefault (stripHash colors.base);
              interface = {
                brandingColor = lib.mkDefault (stripHash accentHex);
                helpColor = lib.mkDefault (stripHash accentHex);
                helpColorBright = lib.mkDefault (stripHash accentHex);
              };
              graphicalTerminal = {
                palette = lib.mkDefault (
                  lib.concatMapStringsSep ";" stripHash [
                    colors.base
                    colors.red
                    colors.green
                    colors.yellow
                    colors.blue
                    colors.pink
                    colors.teal
                    colors.text
                  ]
                );
                brightPalette = lib.mkDefault (
                  lib.concatMapStringsSep ";" stripHash [
                    colors.surface2
                    colors.red
                    colors.green
                    colors.yellow
                    colors.blue
                    colors.pink
                    colors.teal
                    colors.text
                  ]
                );
                background = lib.mkDefault (stripHash colors.base);
                foreground = lib.mkDefault (stripHash colors.text);
                brightBackground = lib.mkDefault (stripHash colors.surface2);
                brightForeground = lib.mkDefault (stripHash colors.text);
              };
            };

            console.colors = lib.mkIf config.console.enable (
              lib.mkDefault (
                map stripHash [
                  colors.base
                  colors.red
                  colors.green
                  colors.yellow
                  colors.blue
                  colors.pink
                  colors.teal
                  colors.subtext1
                  colors.surface2
                  colors.red
                  colors.green
                  colors.yellow
                  colors.blue
                  colors.pink
                  colors.teal
                  colors.subtext0
                ]
              )
            );
          };

        darwin =
          { config, ... }:
          {
            # TODO: Remove local JankyBorders palette wiring once upstream
            # catppuccin/nix adds an official module (catppuccin/nix#545).
            services.jankyborders = lib.mkIf config.services.jankyborders.enable {
              active_color = lib.mkDefault (argb accentHex);
              inactive_color = lib.mkDefault (argb colors.surface0);
            };
          };

        homeManager =
          { config, pkgs, ... }:
          let
            inherit (pkgs.stdenv.hostPlatform) isLinux;
          in
          {
            imports = [ inputs.catppuccin.homeModules.catppuccin ];

            catppuccin = {
              enable = true;
              autoEnable = true;
              inherit flavor accent;
              # TODO: Re-enable catppuccin.starship and drop the local Starship
              # palette workaround once upstream catppuccin/nix eliminates IFD
              # (catppuccin/nix#392; tty/skim PR: catppuccin/nix#1089).
              starship.enable = false;
              cursors.enable = lib.mkIf isLinux (lib.mkDefault true);
              tmux.extraConfig = ''
                set -g status-position top
                set -g status-right-length 100
                set -g status-left-length 100
                set -g @catppuccin_window_status_style "rounded"
                set -g status-left ""
                set -g status-right "#{E:@catppuccin_status_session}"
                set -agF status-right "#{E:@catppuccin_status_battery}"
                set -agF status-right "#{E:@catppuccin_status_date_time}"
              '';
            };

            programs = {
              starship.settings = lib.mkIf config.programs.starship.enable {
                palette = lib.mkDefault "catppuccin_${flavor}";
                palettes."catppuccin_${flavor}" = colors;
              };

              # TODO: Remove local Ashell palette wiring once upstream
              # catppuccin/nix adds an official port/module.
              ashell.settings.appearance = lib.mkIf config.programs.ashell.enable {
                primary_color = {
                  base = lib.mkDefault accentHex;
                  text = lib.mkDefault colors.base;
                };
                success_color = lib.mkDefault colors.green;
                warning_color = lib.mkDefault colors.yellow;
                danger_color = lib.mkDefault colors.red;
                text_color = lib.mkDefault colors.text;
                workspace_colors = lib.mkDefault [
                  accentHex
                  colors.blue
                  colors.peach
                ];
                background_color = {
                  base = lib.mkDefault colors.base;
                  weak = lib.mkDefault colors.surface0;
                  strong = lib.mkDefault colors.surface1;
                };
              };
            };

            home.pointerCursor = lib.mkIf isLinux {
              enable = lib.mkDefault true;
              gtk.enable = lib.mkDefault true;
              size = lib.mkDefault 24;
            };

            gtk = lib.mkIf isLinux {
              enable = lib.mkDefault true;
              colorScheme = lib.mkDefault (if isLight then "light" else "dark");
            };
          };
      };
    in
    themes.${name};
}
