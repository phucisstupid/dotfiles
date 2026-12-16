{ lib, ... }:
let
  mkGreetd =
    {
      command ? "start-hyprland",
    }:
    {
      nixos =
        {
          config,
          pkgs,
          ...
        }:
        {
          services.greetd = {
            enable = true;
            useTextGreeter = true;
            settings.default_session.command = lib.concatStringsSep " " (
              [
                (lib.getExe pkgs.tuigreet)
                "--time"
                "--remember"
                "--remember-session"
                "--sessions"
                "${config.services.displayManager.sessionData.desktops}/share/wayland-sessions"
              ]
              ++ lib.optionals (command != null) [
                "--cmd"
                (lib.escapeShellArg command)
              ]
            );
          };
        };
    };
in
{
  den.aspects.display-manager.greetd = (mkGreetd { }) // {
    __functor = _: args: mkGreetd (if builtins.isString args then { command = args; } else args);
  };
}
