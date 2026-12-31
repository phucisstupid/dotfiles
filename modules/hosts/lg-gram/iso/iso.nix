{
  den,
  inputs,
  self,
  ...
}:
let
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
      installCommand = lib.getExe' installer installer.name;
      # greetd runs this once on tty1, before the live desktop needs a GPU.
      liveSession = pkgs.writeShellScript "lg-gram-live-session" ''
        if [[ -d /sys/firmware/efi ]]; then
          printf '\033[2J\033[HLG Gram NixOS installer  |  Colemak-DH keyboard\n\n'
          if TERM=linux ${installCommand}; then
            read -rp 'Press Enter to power off, then remove the USB. ' && exec sudo systemctl poweroff
          else
            read -rp 'Press Enter to open the live desktop. '
          fi
        fi
        exec ${den.hosts.x86_64-linux.lg-gram.greetdCommand}
      '';
    in
    {
      imports = [ (modulesPath + "/installer/cd-dvd/installation-cd-base.nix") ];

      boot.loader.limine.enable = lib.mkForce false;
      isoImage = {
        edition = "lg-gram";
        squashfsCompression = "zstd -Xcompression-level 6";
      };

      environment.etc.dotfiles.source = self.outPath;
      environment.systemPackages = [
        inputs.disko.packages.${pkgs.stdenv.hostPlatform.system}.disko
        pkgs.nixos-facter
        installer
        (pkgs.makeDesktopItem {
          inherit (installer) name;
          desktopName = "Install NixOS on LG Gram";
          icon = "drive-harddisk";
          exec = "${lib.getExe pkgs.ghostty} --wait-after-command -e ${installCommand}";
          categories = [ "System" ];
        })
      ];

      services = {
        greetd.settings.initial_session = {
          user = "phuclee";
          command = toString liveSession;
        };
        openssh.enable = false;
        getty.helpLine = lib.mkForce ''
          The UEFI installer opens on tty1 (Ctrl+Alt+F1). Run nmtui to connect to Wi-Fi.
        '';
      };

      # Avoid locking a passwordless session or mounting attached drives on login.
      home-manager.users.phuclee = {
        services.hypridle.enable = lib.mkForce false;
        systemd.user.services.automount.Install.WantedBy = lib.mkForce [ ];
      };
    };

  live = self.nixosConfigurations.lg-gram.extendModules { modules = [ liveModule ]; };
in
{
  den.aspects.lg-gram.packages.lg-gram-iso = live.config.system.build.isoImage;
}
