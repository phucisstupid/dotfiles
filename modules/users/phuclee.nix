{ den, ... }: {
  den.aspects.phuclee.includes = with den.aspects; [
    (desktop { windowManager = window-manager.hyprland; })
  ];
}
