{
  den.aspects.cli = {
    bottom.homeManager.programs.bottom.enable = true;
    broot.homeManager.programs.broot.enable = true;
    concord.homeManager.programs.concord.enable = true;
    dust.homeManager = { pkgs, ... }: { home.packages = [ pkgs.dust ]; };
    gh.homeManager.programs.gh.enable = true;
    gh-dash.homeManager.programs.gh-dash.enable = true;
    jq.homeManager.programs.jq.enable = true;
    tldr.homeManager.programs.tealdeer.enable = true;
  };
}
