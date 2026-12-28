{ self, lib, ... }:
let
  launcherSrc = lib.fileset.toSource {
    root = ../..;
    fileset = lib.fileset.unions [
      ../../dotfiles
      ../../tests/dotfiles-host.sh
    ];
  };
  automountSrc = lib.fileset.toSource {
    root = ../..;
    fileset = lib.fileset.unions [
      ../../modules/aspects/desktop/_automount.sh
      ../../tests/automount.sh
    ];
  };
  tmuxScriptsSrc = lib.fileset.toSource {
    root = ../..;
    fileset = lib.fileset.unions [
      ../../modules/aspects/terminal/_tmux-battery.sh
      ../../modules/aspects/terminal/_tmux-keybindings.sh
      ../../modules/aspects/terminal/_sesh.sh
      ../../tests/tmux-scripts.sh
    ];
  };
in
{
  perSystem =
    { config, pkgs, ... }:
    let
      dash = lib.getExe pkgs.dash;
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
      }
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
        darwin-macbook-air-smoke = evalCheck "macbook-air" self.darwinConfigurations.MacBook-Air.system;
      }
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
        nixos-lg-gram-smoke = evalCheck "lg-gram" lgGram.config.system.build.toplevel;
      };
    };
}
