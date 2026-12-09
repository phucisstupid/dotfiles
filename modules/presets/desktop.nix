{ den, ... }: {
  den.aspects.desktop =
    {
      windowManager,
      flavor ? "mocha",
      accent ? "mauve",
    }:
    {
      includes = with den.aspects; [
        shell.fish
        (appearance.theme {
          name = "catppuccin";
          inherit flavor accent;
        })
        (appearance.font {
          name = "Maple Mono NF";
          size = 17;
          package = pkgs: pkgs.maple-mono.NF;
        })
        windowManager
        editor.lazyvim
        terminal.default.ghostty
        multiplexer.tmux
        browser.default.helium
        app.spotify
        command-line
      ];
    };
}
