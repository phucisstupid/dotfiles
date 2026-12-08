{ lib, ... }:
{
  den.aspects.appearance.font = {
    __functor =
      _:
      {
        name,
        size ? null,
        package ? null,
      }:
      let
        inherit (lib) mkDefault mkIf optionalAttrs;
        defaultName = mkDefault name;
        defaultSizes = keys: optionalAttrs (size != null) (lib.genAttrs keys (_: mkDefault size));
        resolvePkg = pkgs: if builtins.isFunction package then package pkgs else package;
        fontPackages = pkg: mkIf (pkg != null) [ pkg ];
        systemFonts = { pkgs, ... }: { fonts.packages = fontPackages (resolvePkg pkgs); };
      in
      {
        nixos = systemFonts;
        darwin = systemFonts;

        homeManager =
          {
            config,
            pkgs,
            ...
          }:
          let
            pkg = resolvePkg pkgs;
          in
          {
            home.packages = fontPackages pkg;

            fonts.fontconfig = {
              enable = mkDefault true;
              defaultFonts.monospace = [ name ];
            };

            programs = {
              ashell.settings.appearance.font_name = mkIf config.programs.ashell.enable defaultName;

              ghostty.settings = mkIf config.programs.ghostty.enable (
                { font-family = defaultName; } // defaultSizes [ "font-size" ]
              );

              kitty.font = mkIf config.programs.kitty.enable (
                {
                  name = defaultName;
                }
                // defaultSizes [ "size" ]
                // optionalAttrs (pkg != null) { package = mkDefault pkg; }
              );

              wezterm.settings = mkIf config.programs.wezterm.enable (
                {
                  font = mkDefault (lib.generators.mkLuaInline "wezterm.font(${lib.generators.toLua { } name})");
                }
                // defaultSizes [ "font_size" ]
              );

              zed-editor.userSettings = mkIf config.programs.zed-editor.enable (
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
  };
}
