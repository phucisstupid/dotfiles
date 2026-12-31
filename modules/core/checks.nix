{
  den,
  self,
  lib,
  ...
}:
let
  # Force host assertions without building the system closure.
  evalCheck =
    pkgs: name: system:
    builtins.seq system.drvPath (pkgs.runCommand name { } ''touch "$out"'');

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

  checkSource =
    paths:
    lib.fileset.toSource {
      root = ../..;
      fileset = lib.fileset.unions paths;
    };
  launcherSrc = checkSource [
    ../../dotfiles
    ../../tests/dotfiles-host.sh
  ];
  automountSrc = checkSource [
    ../../modules/aspects/desktop/_automount.sh
    ../../tests/automount.sh
  ];
  tmuxScriptsSrc = checkSource [
    ../../modules/aspects/terminal/_tmux-battery.sh
    ../../modules/aspects/terminal/_tmux-keybindings.sh
    ../../modules/aspects/terminal/_sesh.sh
    ../../tests/tmux-scripts.sh
  ];
in
{
  den = {
    schema.flake-system.includes = [ den.aspects.dotfiles-checks ];

    aspects = {
      dotfiles-checks = {
        # Build the checks for this system without evaluating the bare NixOS host.
        packages = { pkgs, ... }: {
          dotfiles-checks = pkgs.linkFarm "dotfiles-checks" self.checks.${pkgs.stdenv.hostPlatform.system};
        };

        checks =
          { pkgs, ... }:
          let
            dash = lib.getExe pkgs.dash;
          in
          {
            automount-script = pkgs.runCommand "automount-script-check" { } ''
              ${dash} -n ${automountSrc}/modules/aspects/desktop/_automount.sh
              AUTOMOUNT_SHELL=${dash} ${dash} ${automountSrc}/tests/automount.sh
              touch "$out"
            '';
            tmux-scripts = pkgs.runCommand "tmux-scripts-check" { } ''
              ${dash} -n ${tmuxScriptsSrc}/modules/aspects/terminal/_tmux-battery.sh
              ${dash} -n ${tmuxScriptsSrc}/modules/aspects/terminal/_tmux-keybindings.sh
              ${dash} -n ${tmuxScriptsSrc}/modules/aspects/terminal/_sesh.sh
              TMUX_TEST_SHELL=${dash} ${dash} ${tmuxScriptsSrc}/tests/tmux-scripts.sh
              touch "$out"
            '';
            dotfiles-launcher = pkgs.runCommand "dotfiles-launcher-check" { } ''
              ${dash} -n ${launcherSrc}/dotfiles
              DOTFILES_SHELL=${dash} ${dash} ${launcherSrc}/tests/dotfiles-host.sh
              sh -n ${launcherSrc}/dotfiles
              sh ${launcherSrc}/tests/dotfiles-host.sh
              touch "$out"
            '';
          };
      };

      MacBook-Air.checks = { pkgs, ... }: {
        darwin-macbook-air-smoke =
          evalCheck pkgs "macbook-air"
            self.darwinConfigurations.MacBook-Air.system;
      };

      lg-gram.checks = { pkgs, ... }: {
        nixos-lg-gram-smoke = evalCheck pkgs "lg-gram" lgGram.config.system.build.toplevel;
      };
    };
  };
}
