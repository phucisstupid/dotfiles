{ lib, ... }:
let
  resolver =
    {
      servers,
      tlsHost,
      strict ? true,
    }:
    {
      # macOS networking.dns configures plain DNS servers (no native DoT);
      # NixOS configures DNS-over-TLS via systemd-resolved below.
      darwin.networking.dns = servers;

      nixos = {
        networking = {
          nameservers = map (server: "${server}#${tlsHost}") servers;

          # In strict mode, keep NetworkManager out of DNS management and disable
          # its systemd-resolved D-Bus sync so DHCP-assigned DNS servers cannot
          # leak plaintext queries or conflict with strict DoT. Priority 90
          # overrides nixpkgs resolved.nix's priority-100 `"systemd-resolved"`
          # without locking out host-level `lib.mkForce` overrides.
          networkmanager = lib.mkIf strict {
            dns = lib.mkOverride 90 "none";
            settings.main.systemd-resolved = lib.mkDefault false;
          };
        };

        services.resolved = {
          enable = true;
          settings.Resolve = {
            DNSOverTLS = lib.mkDefault (if strict then "true" else "opportunistic");
            Domains = lib.mkIf strict (lib.mkDefault [ "~." ]);
            FallbackDNS = lib.mkIf strict (lib.mkDefault [ ]);
          };
        };
      };
    };

  mkProvider =
    args:
    resolver args
    // {
      opportunistic = resolver (args // { strict = false; });
    };
in
{
  den.aspects.dns = {
    cloudflare = mkProvider {
      tlsHost = "cloudflare-dns.com";
      servers = [
        "1.1.1.1"
        "1.0.0.1"
        "2606:4700:4700::1111"
        "2606:4700:4700::1001"
      ];
    };
    google = mkProvider {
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
