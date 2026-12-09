{ den, ... }: {
  den.aspects.phuclee.includes = with den.aspects; [
    (tui { })
    window-manager.hyprland
    terminal.default.ghostty
    browser.default.helium
  ];
}
