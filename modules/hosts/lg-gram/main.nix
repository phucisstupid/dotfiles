{ den, ... }:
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
    };
  };
}
