{
  den.aspects.cli.nh.homeManager =
    { config, ... }:
    {
      programs.nh = {
        enable = true;
        flake = "${config.home.homeDirectory}/dotfiles";
        clean = {
          enable = true;
          extraArgs = [
            "--keep"
            "5"
            "--keep-since"
            "7d"
            "--keep-one"
          ];
        };
      };
    };
}
