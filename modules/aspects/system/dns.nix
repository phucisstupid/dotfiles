let
  resolver =
    { servers, tlsHost }:
    let
      tlsServers = map (server: "${server}#${tlsHost}") servers;
    in
    {
      darwin.networking.dns = servers;

      nixos = {
        networking.nameservers = tlsServers;

        services.resolved = {
          enable = true;
          settings.Resolve = {
            DNSOverTLS = "true";
            DNSSEC = "allow-downgrade";
            Domains = [ "~." ];
            FallbackDNS = tlsServers;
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
