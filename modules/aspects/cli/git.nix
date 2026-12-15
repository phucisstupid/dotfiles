{
  den.aspects.cli.git =
    { user, ... }:
    {
      homeManager =
        { lib, pkgs, ... }:
        {
          programs.git = {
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
              core = {
                untrackedCache = true;
              }
              // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
                fsmonitor = true;
              };
              branch.sort = "-committerdate";
              tag.sort = "version:refname";
              diff = {
                algorithm = "histogram";
                colorMoved = "plain";
                mnemonicPrefix = true;
                renames = true;
              };
              merge.conflictStyle = "zdiff3";
              rerere = {
                enabled = true;
                autoupdate = true;
              };
              pull.rebase = true;
              rebase = {
                autoSquash = true;
                autoStash = true;
                updateRefs = true;
              };
              fetch = {
                prune = true;
                pruneTags = true;
                all = true;
              };
              push = {
                default = "simple";
                autoSetupRemote = true;
                followTags = true;
              };
              commit.verbose = true;
              column.ui = "auto";
              help.autocorrect = "prompt";
            };
          };
        };
    };
}
