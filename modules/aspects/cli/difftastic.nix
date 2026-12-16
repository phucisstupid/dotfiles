{
  den.aspects.cli.difftastic.homeManager =
    { config, lib, ... }:
    {
      programs = {
        difftastic = {
          enable = true;
          git = {
            enable = true;
            mode = "difftool";
          };
        };

        lazygit.settings = lib.mkIf config.programs.lazygit.enable {
          git.diffRenderers = lib.mkAfter [
            {
              type = "extDiff";
              command = "difft --color=always";
            }
          ];
        };
      };
    };
}
