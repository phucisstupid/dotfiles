{ den, ... }:
{
  den.aspects.desktop.includes = with den.aspects; [
    appearance.catppuccin
    appearance.font
    terminal.default.ghostty
    browser.default.helium
  ];
}
