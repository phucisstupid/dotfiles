{
  den.aspects.cli.delta.homeManager =
    { config, lib, ... }:
    {
      programs = {
        delta = {
          enable = true;
          enableGitIntegration = true;
          enableJujutsuIntegration = true;
          options = {
            navigate = true;
            line-numbers = true;
            hyperlinks = true;
          };
        };

        lazygit.settings = lib.mkIf config.programs.lazygit.enable {
          git.diffRenderers = lib.mkBefore [
            {
              colorArg = "always";
              command = "delta --paging=never --hyperlinks-file-link-format=\"lazygit-edit://{path}:{line}\"";
            }
          ];
        };
      };
    };
}
