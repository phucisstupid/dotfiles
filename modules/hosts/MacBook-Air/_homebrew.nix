{
  homebrew = {
    enable = true;

    # Keep activation idempotent (defaults: autoUpdate = false, upgrade = false,
    # cleanup = "none"); run `brew upgrade` explicitly when updating casks.
    onActivation.extraEnv = {
      HOMEBREW_NO_ANALYTICS = "1";
      HOMEBREW_NO_ENV_HINTS = "1";
    };

    taps = [
      {
        # Avoid whole-tap trust on a third-party repo; the fully-qualified cask
        # entry below scopes Homebrew 6+ tap trust to antigravity-tools alone.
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
      "hopper-disassembler"
      "lbjlaq/antigravity-manager/antigravity-tools"
      "phucisstupid/tap/nocaps"
      "phucisstupid/tap/wink"
      "protonvpn"
      "t3-code"
    ];
  };
}
