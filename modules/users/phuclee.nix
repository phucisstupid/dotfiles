{ den, lib, ... }:
{
  den = {
    users.phuclee = import ./_identity.nix { inherit lib; };

    aspects.phuclee.includes = with den.aspects; [
      shell.default.fish
      editor.default.lazyvim
      tui
      desktop
      window-manager.hyprland
      status-bar.ashell
      screen-locker.hyprlock
      desktop.hyprsunset
      desktop.hyprpaper
      desktop.udiskie
    ];
  };
}
