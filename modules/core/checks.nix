{
  self,
  inputs,
  den,
  lib,
  ...
}:
let
  launcherSrc = lib.fileset.toSource {
    root = ../..;
    fileset = lib.fileset.unions [
      ../../dotfiles
      ../../tests/dotfiles-host.sh
    ];
  };

  helpers = import ./_checks-helpers.nix { inherit inputs lib; };
in
{
  perSystem =
    { pkgs, ... }:
    {
      checks = {
        dotfiles-launcher = pkgs.runCommand "dotfiles-launcher-check" { } ''
          sh -n ${launcherSrc}/dotfiles
          sh ${launcherSrc}/tests/dotfiles-host.sh
          touch "$out"
        '';
      }
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin (
        import ./_checks-darwin.nix {
          inherit
            self
            den
            lib
            pkgs
            helpers
            ;
        }
      )
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux (
        import ./_checks-nixos.nix {
          inherit
            self
            den
            lib
            pkgs
            helpers
            ;
        }
      );
    };
}
