{
  den.aspects.cli.navi.homeManager =
    { config, lib, ... }:
    {
      programs.navi = {
        enable = true;
        settings = lib.mkIf config.programs.tealdeer.enable {
          client.tealdeer = true;
        };
      };
    };
}
