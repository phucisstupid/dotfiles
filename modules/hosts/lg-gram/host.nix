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
        dns.cloudflare
        (facter ./facter.json)
        keyboard.colemak-dh
        keyboard.caps2esc
      ];

      nixos = {
        boot = {
          loader.limine.enable = true;
          tmp.cleanOnBoot = lib.mkDefault true;
        };

        networking.networkmanager.enable = true;

        security.rtkit.enable = true;
        services.pipewire = {
          enable = true;
          alsa.enable = true;
          alsa.support32Bit = true;
          pulse.enable = true;
        };

        hardware.bluetooth = {
          enable = true;
          powerOnBoot = false;
        };
      };
    };
  };
}
