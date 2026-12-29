{ den, ... }:
{
  den.aspects.phuclee.includes = with den.aspects; [
    shell.default.fish
    editor.default.lazyvim
    tui
    desktop
    window-manager.hyprland
    status-bar
    screen-locker.hyprlock
    desktop.hyprsunset
    desktop.automount
  ];
}
