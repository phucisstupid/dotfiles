{
  den.aspects.app.spotifast.homeManager =
    { pkgs, ... }:
    {
      home.packages = [ pkgs.spotifast ];
    };
}
