{ den, ... }:
{
  den = {
    hosts.aarch64-darwin.MacBook-Air.users.wow = {
      fullName = "phucisstupid";
      email = "125681538+phucisstupid@users.noreply.github.com";
    };

    aspects.MacBook-Air.includes = [ den.aspects.dns.cloudflare ];
    aspects.MacBook-Air.wow.includes = [ den.batteries.primary-user ];
  };
}
