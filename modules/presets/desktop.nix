{ den, ... }:
{
  den.aspects.desktop.includes = with den.aspects; [
    (appearance.theme {
      name = "catppuccin";
      flavor = "mocha";
      accent = "mauve";
    })
    (appearance.font {
      name = "Maple Mono NF";
      size = 17;
      package = pkgs: pkgs.maple-mono.NF;
    })
    terminal.default.ghostty
    browser.default.helium
    app.spotifast
  ];
}
