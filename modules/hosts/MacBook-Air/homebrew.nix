{
  den.aspects.MacBook-Air.darwin.homebrew = {
    enable = true;
    greedyCasks = true;

    onActivation = {
      autoUpdate = true;
      upgrade = true;
      cleanup = "uninstall";
      extraEnv = {
        HOMEBREW_AUTO_UPDATE_SECS = "0";
        HOMEBREW_NO_ANALYTICS = "1";
        HOMEBREW_NO_ENV_HINTS = "1";
      };
    };

    taps = [
      {
        name = "lbjlaq/antigravity-manager";
        clone_target = "https://github.com/lbjlaq/Antigravity-Manager";
        trusted = true;
      }
      {
        name = "phucisstupid/tap";
        trusted = true;
      }
    ];

    casks = [
      "antigravity"
      "chatgpt"
      "hopper-disassembler"
      "lbjlaq/antigravity-manager/antigravity-tools"
      "phucisstupid/tap/nocaps"
      "phucisstupid/tap/wink"
      "protonvpn"
    ];
  };
}
