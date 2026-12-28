{ den, ... }:
{
  den.aspects.wow.includes = with den.aspects; [
    shell.default.fish
    editor.default.lazyvim
    tui
    desktop
    window-manager.aerospace
    status-bar
  ];
}
