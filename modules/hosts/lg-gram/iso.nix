{ inputs, self, ... }:
let
  target = self.nixosConfigurations.lg-gram.config;
  liveModule =
    {
      lib,
      modulesPath,
      pkgs,
      ...
    }:
    let
      installer = pkgs.writeShellApplication {
        name = "install-lg-gram";
        runtimeInputs = [
          pkgs.jq
          pkgs.util-linux
        ];
        text = builtins.readFile ./_install.sh;
      };
    in
    {
      imports = [ (modulesPath + "/installer/cd-dvd/installation-cd-minimal.nix") ];

      isoImage.edition = "lg-gram";
      # The guided installation uses the pinned flake.
      system.installer.channel.enable = false;
      documentation.enable = lib.mkForce false;

      nix.settings = {
        inherit (target.nix.settings) experimental-features extra-substituters extra-trusted-public-keys;
      };
      services = {
        openssh.enable = false;
        xserver.xkb = {
          inherit (target.services.xserver.xkb) layout variant;
        };
        getty.helpLine = lib.mkForce ''
          The UEFI installer opens on tty1 (Ctrl+Alt+F1). Run nmtui to connect to Wi-Fi.
        '';
      };
      console.useXkbConfig = true;

      environment.etc.dotfiles.source = self.outPath;
      environment.systemPackages = [
        pkgs.nixos-facter
        installer
      ];

      # The minimal profile logs in as nixos. Keep other consoles free for recovery.
      programs.bash.loginShellInit = ''
        if [ "$USER" = nixos ] && [ "$(tty)" = /dev/tty1 ] && [ -d /sys/firmware/efi ]; then
          printf '\033[2J\033[HLG Gram NixOS installer  |  Colemak-DH keyboard\n\n'
          if ${lib.getExe' installer installer.name}; then
            read -rp 'Press Enter to power off, then remove the USB. ' && sudo systemctl poweroff
          else
            echo 'Recovery shell. Use nmtui for Wi-Fi. If you cancelled before erasing, run install-lg-gram to retry.'
          fi
        fi
      '';
    };

  live = inputs.nixpkgs.lib.nixosSystem {
    system = target.nixpkgs.hostPlatform.system;
    modules = [ liveModule ];
  };
in
{
  den.aspects.lg-gram.packages.lg-gram-iso = live.config.system.build.isoImage;
}
