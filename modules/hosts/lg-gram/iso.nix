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
      ];

      services = {
        greetd.settings.initial_session = {
          user = "phuclee";
          command = den.hosts.x86_64-linux.lg-gram.greetdCommand;
        };
        openssh.enable = false;
        getty.helpLine = lib.mkForce ''
          Run nmtui to connect to Wi-Fi. See /etc/dotfiles/docs/lg-gram.md for installation.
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
