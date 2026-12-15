{
  den.aspects.cli.mise.homeManager.programs.mise = {
    enable = true;
    mutableSettings = true;
    globalConfig.tools = {
      antigravity-cli = "latest";
      codex = "latest";
      node = "latest";
      opencode = {
        version = "latest";
        allow_builds = [ "@opencode/cli" ];
      };
      rea = "latest";
      rtk = "latest";
    };
  };
}
