{
  den.aspects.cli.bat.homeManager =
    { pkgs, ... }:
    {
      programs.bat = {
        enable = true;
        config.style = "numbers,changes,header";
        extraPackages = [ pkgs.bat-extras.batman ];
      };

      home.shellAliases.man = "batman";
    };
}
