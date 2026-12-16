{ den, lib, ... }:
{
  den = {
    hosts.x86_64-linux.lg-gram.users.phuclee = {
      fullName = "phucisstupid";
      email = "125681538+phucisstupid@users.noreply.github.com";
    };

    aspects.lg-gram = {
      phuclee.includes = [ den.batteries.primary-user ];
      includes = with den.aspects; [
        display-manager.greetd
        dns.cloudflare
        (facter ./facter.json)
        keyboard.colemak-dh
        keyboard.caps2esc
        nix-caches
      ];

      nixos =
        { pkgs, ... }:
        {
          boot = {
            loader.limine = {
              enable = true;
              enableNg = true;
              maxGenerations = 10;
            };
            tmp.cleanOnBoot = lib.mkDefault true;
          };

          environment.sessionVariables.NIXOS_OZONE_WL = "1";

          fonts = {
            packages = with pkgs; [
              inter
              noto-fonts-color-emoji
            ];
            fontconfig.defaultFonts = {
              sansSerif = [ "Inter" ];
              emoji = [ "Noto Color Emoji" ];
            };
          };

          networking.networkmanager.enable = true;

          nix.optimise.automatic = true;

          programs.nix-ld.enable = true;

          security.rtkit.enable = true;
          services = {
            fwupd.enable = true;
            logind.settings.Login.HandlePowerKey = "suspend";
            pipewire = {
              enable = true;
              alsa.enable = true;
              alsa.support32Bit = true;
              pulse.enable = true;
            };
            power-profiles-daemon.enable = true;
            upower.enable = true;
          };

          hardware.bluetooth = {
            enable = true;
            powerOnBoot = false;
            settings.General.Experimental = true;
          };

          zramSwap = {
            enable = true;
            memoryPercent = 50;
          };
        };
    };
  };
}
