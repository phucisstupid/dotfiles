_: {
  den.aspects.cli = {
    fd.homeManager.programs.fd = {
      enable = true;
      hidden = true;
      ignores = [ ".git/" ];
    };

    ripgrep.homeManager =
      {
        config,
        lib,
        pkgs,
        ...
      }:
      {
        programs.ripgrep = {
          enable = true;
          arguments = [
            "--max-columns=150"
            "--max-columns-preview"
            "--hidden"
            "--glob=!.git/*"
            "--smart-case"
          ];
        };

        programs.bat.extraPackages = [ pkgs.bat-extras.batgrep ];
        home.shellAliases.rg = lib.mkIf config.programs.bat.enable "batgrep";
      };
  };
}
