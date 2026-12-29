{ den, lib, ... }:
{
  den.aspects.appearance.font =
    { user, ... }:
    let
      inherit (lib) mkDefault mkIf optionalAttrs;
      inherit (user.desktopFont) name size package;
      defaultName = mkDefault name;
      defaultSizes = keys: optionalAttrs (size != null) (lib.genAttrs keys (_: mkDefault size));
      fontPackages = pkgs: lib.optional (package != null) (package pkgs);
    in
    {
      os = { pkgs, ... }: { fonts.packages = fontPackages pkgs; };

      homeManager =
        {
          pkgs,
          user,
          ...
        }:
        let
          inherit (pkgs.stdenv.hostPlatform) isLinux;
        in
        {
          home.packages = fontPackages pkgs;

          fonts.fontconfig = {
            enable = mkDefault true;
            defaultFonts.monospace = [ name ];
          };

          programs = {
            ashell.settings.appearance.font_name = mkIf (
              isLinux && user.hasAspect den.aspects.status-bar
            ) defaultName;

            ghostty.settings = mkIf (user.hasAspect den.aspects.terminal.ghostty) (
              { font-family = defaultName; } // defaultSizes [ "font-size" ]
            );

            hyprlock.settings.input-field.font_family = mkIf (
              isLinux && user.hasAspect den.aspects.screen-locker.hyprlock
            ) defaultName;

            kitty.font = mkIf (user.hasAspect den.aspects.terminal.kitty) (
              {
                name = defaultName;
              }
              // defaultSizes [ "size" ]
              // optionalAttrs (package != null) { package = mkDefault (package pkgs); }
            );

            vicinae.settings.font.normal.family = mkIf (
              isLinux && user.hasAspect den.aspects.app.vicinae
            ) defaultName;

            zathura.options.font = mkIf (user.hasAspect den.aspects.app.zathura) (mkDefault "${name} 12");

            zed-editor.userSettings = mkIf (user.hasAspect den.aspects.editor.zed-editor) (
              {
                buffer_font_family = defaultName;
                ui_font_family = defaultName;
                terminal = {
                  font_family = defaultName;
                }
                // defaultSizes [ "font_size" ];
              }
              // defaultSizes [
                "buffer_font_size"
                "ui_font_size"
              ]
            );
          };
        };
    };
}
