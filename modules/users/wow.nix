{ den, lib, ... }:
{
  den = {
    users.wow = import ./_identity.nix { inherit lib; };

    aspects.wow.includes = with den.aspects; [
      shell.default.fish
      editor.default.lazyvim
      tui
      desktop
      window-manager.aerospace
    ];
  };
}
