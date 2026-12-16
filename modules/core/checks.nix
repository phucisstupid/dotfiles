{ self, lib, ... }:
let
  launcherSrc = lib.fileset.toSource {
    root = ../..;
    fileset = lib.fileset.unions [
      ../../dotfiles
      ../../tests/dotfiles-host.sh
    ];
  };
in
{
  perSystem =
    { config, pkgs, ... }:
    let
      # Force host assertions without building the system closure.
      evalCheck = name: system: builtins.seq system.drvPath (pkgs.runCommand name { } ''touch "$out"'');

      # The real report and root mount live in the laptop's local flake.
      lgGram = self.nixosConfigurations.lg-gram.extendModules {
        modules = [
          {
            hardware.facter.reportPath = builtins.toFile "facter.json" "{}";
            fileSystems."/" = {
              device = "/dev/null";
              fsType = "ext4";
            };
          }
        ];
      };
    in
    {
      # Build this system's checks without evaluating the bare NixOS host.
      packages.dotfiles-checks = pkgs.linkFarm "dotfiles-checks" config.checks;

      checks = {
        dotfiles-launcher = pkgs.runCommand "dotfiles-launcher-check" { } ''
          sh -n ${launcherSrc}/dotfiles
          sh ${launcherSrc}/tests/dotfiles-host.sh
          touch "$out"
        '';
      }
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
        darwin-macbook-air-smoke = evalCheck "macbook-air" self.darwinConfigurations.MacBook-Air.system;
      }
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
        nixos-lg-gram-smoke = evalCheck "lg-gram" lgGram.config.system.build.toplevel;
      };
    };
}
