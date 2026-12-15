{ den, ... }: {
  den.aspects.phuclee.includes = with den.aspects; [
    shell.default.fish
    editor.default.lazyvim
    tui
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
    window-manager.hyprland
    status-bar.ashell
    screen-locker.hyprlock
    terminal.default.ghostty
    browser.default.helium
    app.spotify
  ];
}
