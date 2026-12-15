{
  den.aspects.cli.television.homeManager.programs.television = {
    enable = true;
    # Keep Ctrl-T owned by fzf and Ctrl-R owned by atuin;
    # pkgs.television already ships native shell completions.
    enableBashIntegration = false;
    enableFishIntegration = false;
    enableZshIntegration = false;
    enableNushellIntegration = false;
  };
}
