{
  den.aspects.cli.bat.homeManager =
    { config, lib, ... }:
    {
      programs.bat = {
        enable = true;
        config.style = "numbers,changes,header";
      };

      home.sessionVariables = {
        MANPAGER = "sh -c 'col -bx | ${lib.getExe config.programs.bat.package} -l man -p'";
        MANROFFOPT = "-c";
      };
    };
}
