{ lib, ... }:
let
  resolver =
    { servers, tlsHost }:
    {
      # macOS networking.dns configures plain DNS servers (no native DoT);
      # NixOS enforces strict DNS-over-TLS via systemd-resolved below.
      darwin.networking.dns = servers;

      nixos = {
        networking = {
          nameservers = map (server: "${server}#${tlsHost}") servers;

          # Keep NetworkManager out of DNS management and disable its
          # systemd-resolved D-Bus sync so DHCP-assigned DNS servers cannot
          # leak plaintext queries or conflict with strict DoT.
          networkmanager = {
            dns = lib.mkForce "none";
            settings.main.systemd-resolved = false;
          };
        };

        services.resolved = {
          enable = true;
          settings.Resolve = {
            DNSOverTLS = "true";
            Domains = [ "~." ];
            FallbackDNS = [ ];
          };
        };
      };
    };
in
{
  den.aspects.dns = {
    cloudflare = resolver {
      tlsHost = "cloudflare-dns.com";
      servers = [
        "1.1.1.1"
        "1.0.0.1"
        "2606:4700:4700::1111"
        "2606:4700:4700::1001"
      ];
    };
    google = resolver {
      tlsHost = "dns.google";
      servers = [
        "8.8.8.8"
        "8.8.4.4"
        "2001:4860:4860::8888"
        "2001:4860:4860::8844"
      ];
    };
  };
}
