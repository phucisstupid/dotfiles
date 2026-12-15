{
  den.aspects.cli.direnv.homeManager =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.programs.direnv;
      direnvFishInit = pkgs.runCommandLocal "direnv-init.fish" { } ''
        ${lib.getExe cfg.package} hook fish > "$out"
      '';
    in
    {
      programs = {
        direnv = {
          enable = true;
          silent = true;
          enableGitIntegration = true;
          enableFishIntegration = false;
          mise.enable = true;
        };

        fish.interactiveShellInit = lib.mkIf config.programs.fish.enable (
          lib.mkAfter ''
            if not functions -q __direnv_export_eval
              source ${direnvFishInit}
            end
          ''
        );
      };
    };
}
