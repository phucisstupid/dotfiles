{
  den.aspects.cli.pay-respects.homeManager =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.programs.pay-respects;
      payRespectsFishInit = pkgs.runCommandLocal "pay-respects-init.fish" { } ''
        ${lib.getExe cfg.package} fish ${lib.escapeShellArgs cfg.options} > "$out"
      '';
    in
    {
      programs = {
        pay-respects = {
          enable = true;
          enableFishIntegration = false;
        };

        fish.interactiveShellInit = lib.mkIf config.programs.fish.enable ''
          source ${payRespectsFishInit}
        '';
      };
    };
}
