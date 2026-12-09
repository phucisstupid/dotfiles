{ den, ... }:
let
  asDefault = {
    includes = [ den.aspects.browser.chromium ];
    homeManager =
      { config, lib, ... }:
      lib.mkIf config.programs.chromium.enable {
        home.sessionVariables.BROWSER = "chromium";
      };
  };
in
{
  den.aspects.browser = {
    default.chromium = asDefault;
    chromium = {
      default = asDefault;
      homeManager =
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
  };
}
