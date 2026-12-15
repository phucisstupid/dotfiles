{ den, ... }:
{
  den = {
    hosts.aarch64-darwin.MacBook-Air.users.wow = {
      fullName = "phucisstupid";
      email = "125681538+phucisstupid@users.noreply.github.com";
    };

    aspects.MacBook-Air = {
      includes = with den.aspects; [
        dns.cloudflare
        keyboard.colemak-dh
      ];
      wow.includes = [ den.batteries.primary-user ];

      darwin = {
        imports = [
          ./_homebrew.nix
          ./_system-defaults.nix
        ];

        nix.enable = false; # for Determinate Nix

        security.pam.services.sudo_local = {
          touchIdAuth = true;
          reattach = true;
        };

        networking = {
          knownNetworkServices = [
            "Wi-Fi"
            "Ethernet Adaptor"
            "Thunderbolt Ethernet"
          ];
          applicationFirewall = {
            enable = true;
            enableStealthMode = true;
          };
        };
      };
    };
  };
}
