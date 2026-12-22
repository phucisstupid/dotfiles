{
  den.aspects.cli = {
    bottom.homeManager.programs.bottom.enable = true;
    broot.homeManager.programs.broot.enable = true;
    concord.homeManager.programs.concord.enable = true;
    direnv.homeManager.programs.direnv.enable = true;
    gh.homeManager.programs.gh.enable = true;
    gh-dash.homeManager.programs.gh-dash.enable = true;
    mise.homeManager.programs.mise.enable = true;
    mole.homeManager =
      { lib, pkgs, ... }:
      {
        home.packages = lib.optional pkgs.stdenv.hostPlatform.isDarwin pkgs.mole-cleaner;
      };
    pay-respects.homeManager.programs.pay-respects.enable = true;
    tldr.homeManager.programs.tealdeer.enable = true;
  };
}
