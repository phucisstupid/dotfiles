{ den, ... }:
{
  den = {
    hosts.aarch64-darwin.MacBook-Air.users.wow = { };

    aspects.MacBook-Air = {
      includes = with den.aspects; [
        dns.cloudflare
        keyboard.colemak-dh
      ];
      wow = {
        includes = [ den.batteries.primary-user ];
        homeManager.home.stateVersion = "26.11";
      };

      darwin = {
        imports = [
          ./_homebrew.nix
          ./_system-defaults.nix
        ];

        system.stateVersion = 7;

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
