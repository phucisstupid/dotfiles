{ den, ... }:
{
  den.aspects.cli.delta.homeManager =
    { lib, user, ... }:
    {
      programs = {
        delta = {
          enable = true;
          enableGitIntegration = true;
          enableJujutsuIntegration = user.hasAspect den.aspects.cli.jujutsu;
          options = {
            navigate = true;
            line-numbers = true;
            hyperlinks = true;
          };
        };

        lazygit.settings = lib.mkIf (user.hasAspect den.aspects.cli.lazygit) {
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
