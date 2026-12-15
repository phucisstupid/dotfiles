{
  den.aspects.cli.mise.homeManager =
    { config, ... }:
    {
      # Expose mise shims on PATH instead of spawning `mise activate` + `hook-env`
      # on every interactive Fish startup. Works across non-interactive shells too.
      home.sessionPath = [ "${config.xdg.dataHome}/mise/shims" ];

      programs.mise = {
        enable = true;
        enableFishIntegration = false;
      };
    };
}
