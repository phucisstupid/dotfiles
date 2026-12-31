{ den, ... }:
{
  den.aspects.browser = {
    default.chromium = {
      includes = [ den.aspects.browser.chromium ];
      homeManager =
        { lib, pkgs, ... }:
        lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
          home.sessionVariables.BROWSER = "chromium";
        };
    };

    chromium.homeManager =
      { lib, pkgs, ... }:
      lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
        programs.chromium = {
          enable = true;
          extensions = [
            "ddkjiahejlhfcafbddmgiahcphecmpfh" # uBlock Origin Lite
          ]
          ++ import ./_extensions.nix;
        };
      };
  };
}
