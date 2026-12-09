let
  resolver = servers: {
    darwin.networking.dns = servers;
    nixos.networking.nameservers = servers;
  };
in
{
  den.aspects.dns = {
    cloudflare = resolver [
      "1.1.1.1"
      "1.0.0.1"
      "2606:4700:4700::1111"
      "2606:4700:4700::1001"
    ];
    google = resolver [
      "8.8.8.8"
      "8.8.4.4"
      "2001:4860:4860::8888"
      "2001:4860:4860::8844"
    ];
  };
}
