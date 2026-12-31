{ lib, ... }:
{
  den.schema.host.options.greetdCommand = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = "start-hyprland";
    description = "Default greetd session command, or null to rely on the session chooser.";
  };

  den.aspects.display-manager.greetd.nixos =
    {
      config,
      host,
      pkgs,
      ...
    }:
    let
      command = host.greetdCommand;
    in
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
}
