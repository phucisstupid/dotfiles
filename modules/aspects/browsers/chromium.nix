{ den, ... }:
let
  asDefault = {
    includes = [ den.aspects.browser.chromium ];
    homeManager =
      {
        lib,
        pkgs,
        user,
        ...
      }:
      lib.mkIf (pkgs.stdenv.hostPlatform.isLinux && user.hasAspect den.aspects.browser.chromium) {
        home.sessionVariables.BROWSER = "chromium";
      };
  };
in
{
  den.aspects.browser = {
    default.chromium = asDefault;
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
