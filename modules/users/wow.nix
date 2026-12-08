{ den, ... }: {
  den.aspects.wow.includes = with den.aspects; [
    (desktop { windowManager = window-manager.aerospace; })
  ];
}
