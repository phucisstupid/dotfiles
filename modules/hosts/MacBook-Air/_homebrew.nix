{
  homebrew = {
    enable = true;
    greedyCasks = true;

    onActivation = {
      autoUpdate = true;
      upgrade = true;
      cleanup = "uninstall";
      extraEnv.HOMEBREW_AUTO_UPDATE_SECS = "0";
    };

    taps = [
      {
        name = "lbjlaq/antigravity-manager";
        clone_target = "https://github.com/lbjlaq/Antigravity-Manager";
      }
      {
        name = "phucisstupid/tap";
        trusted = true;
      }
    ];

    casks = [
      "antigravity"
      "bruno"
      "chatgpt"
      "colemak-dh"
      "google-chrome"
      "hopper-disassembler"
      "lbjlaq/antigravity-manager/antigravity-tools"
      "lookaway"
      "phucisstupid/tap/nocaps"
      "phucisstupid/tap/openaway"
      "protonvpn"
      "t3-code"
    ];
  };
}
