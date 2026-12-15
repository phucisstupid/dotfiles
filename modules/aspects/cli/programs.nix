{
  den.aspects.cli = {
    bottom.homeManager.programs.bottom.enable = true;
    broot.homeManager.programs.broot.enable = true;
    concord.homeManager.programs.concord.enable = true;
    direnv.homeManager.programs.direnv.enable = true;
    dust.homeManager = { pkgs, ... }: { home.packages = [ pkgs.dust ]; };
    gh.homeManager.programs.gh.enable = true;
    gh-dash.homeManager.programs.gh-dash.enable = true;
    jq.homeManager.programs.jq.enable = true;
    mise.homeManager.programs.mise.enable = true;
    pay-respects.homeManager.programs.pay-respects.enable = true;
    tldr.homeManager.programs.tealdeer.enable = true;
  };
}
