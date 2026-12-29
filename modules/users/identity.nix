{ lib, ... }:
{
  den.users = lib.genAttrs [ "wow" "phuclee" ] (_: {
    fullName = lib.mkDefault "phucisstupid";
    email = lib.mkDefault "125681538+phucisstupid@users.noreply.github.com";
  });
}
