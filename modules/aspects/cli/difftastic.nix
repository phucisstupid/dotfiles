{
  den.aspects.cli.difftastic.homeManager =
    { lib, ... }:
    {
      programs = {
        difftastic = {
          enable = true;
          git = {
            enable = true;
            mode = "difftool";
          };
        };

        lazygit.settings.git.diffRenderers = lib.mkAfter [
          {
            type = "extDiff";
            command = "difft --color=always";
          }
        ];
      };
    };
}
