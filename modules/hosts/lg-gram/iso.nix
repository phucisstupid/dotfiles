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
          exec = "${lib.getExe pkgs.ghostty} --wait-after-command -e ${installer}/bin/${installer.name}";
          categories = [ "System" ];
        })
      ];

      services = {
        greetd.settings.initial_session = {
          user = "phuclee";
          command = den.hosts.x86_64-linux.lg-gram.greetdCommand;
        };
        openssh.enable = false;
        getty.helpLine = lib.mkForce ''
          Run install-lg-gram for a guided installation. Run nmtui to connect to Wi-Fi.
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
