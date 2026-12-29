{ den, lib, ... }:
{
  den.schema.user.options = {
    catppuccin.flavor = lib.mkOption {
      type = lib.types.str;
      default = "mocha";
    };
    catppuccin.accent = lib.mkOption {
      type = lib.types.str;
      default = "mauve";
    };
    desktopFont.name = lib.mkOption {
      type = lib.types.str;
      default = "Maple Mono NF";
    };
    desktopFont.size = lib.mkOption {
      type = lib.types.nullOr lib.types.ints.positive;
      default = 17;
    };
    desktopFont.package = lib.mkOption {
      type = lib.types.nullOr (lib.types.functionTo lib.types.package);
      default = pkgs: pkgs.maple-mono.NF;
    };
  };

  den.aspects.desktop.includes = with den.aspects; [
    appearance.catppuccin
    appearance.font
    terminal.default.ghostty
    browser.default.helium
  ];
}
