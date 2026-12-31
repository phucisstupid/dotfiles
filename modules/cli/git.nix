{
  den.aspects.cli.git =
    { user, ... }:
    {
      homeManager.programs.git = {
        enable = true;
        ignores = [
          ".DS_Store"
          "._*"
          ".Spotlight-V100"
          ".Trashes"
          "*~"
          "*.swp"
          "*.swo"
        ];
        settings = {
          user = {
            name = user.fullName;
            inherit (user) email;
          };
          init.defaultBranch = "main";
          core.untrackedCache = true;
          branch.sort = "-committerdate";
          tag.sort = "version:refname";
          diff = {
            algorithm = "histogram";
            colorMoved = "plain";
          };
          merge.conflictStyle = "zdiff3";
          fetch.prune = true;
          push.autoSetupRemote = true;
          commit.verbose = true;
        };
      };
    };
}
