{
  den.aspects.cli.zoxide.homeManager =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.programs.zoxide;
      zoxideFishInit = pkgs.runCommandLocal "zoxide-init.fish" { } ''
        ${lib.getExe cfg.package} init fish ${lib.escapeShellArgs cfg.options} > "$out"
      '';
    in
    {
      programs = {
        zoxide = {
          enable = true;
          enableFishIntegration = false;
          options = [ "--cmd=cd" ];
        };

        fish.interactiveShellInit = lib.mkIf config.programs.fish.enable ''
          source ${zoxideFishInit}
        '';
      };
    };
}
