{ den, ... }: {
  den.aspects.wow.includes = with den.aspects; [
    (tui { })
    window-manager.aerospace
    terminal.default.ghostty
    browser.default.helium
  ];
}
