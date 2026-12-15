{
  den.aspects.cli.ssh = {
    homeManager =
      { lib, pkgs, ... }:
      {
        programs.ssh = {
          enable = true;
          enableDefaultConfig = false;
          settings."*" = {
            ControlMaster = "auto";
            ControlPath = "~/.ssh/cm-%C";
            ControlPersist = "10m";
            AddKeysToAgent = lib.mkDefault "yes";
            ServerAliveInterval = 60;
            ServerAliveCountMax = 3;
            HashKnownHosts = true;
          }
          // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
            IgnoreUnknown = "UseKeychain";
            UseKeychain = "yes";
          };
        };
      };

    # Opt-in: route SSH authentication and Git SSH signing through Bitwarden
    # Desktop's SSH agent. Both Homebrew/DMG macOS installs and Linux installs
    # expose `~/.bitwarden-ssh-agent.sock` (override via `IdentityAgent` /
    # `home.sessionVariables.SSH_AUTH_SOCK` for macOS App Store installs).
    bitwarden-agent.homeManager =
      { config, lib, ... }:
      let
        socket = "${config.home.homeDirectory}/.bitwarden-ssh-agent.sock";
      in
      {
        home.sessionVariables.SSH_AUTH_SOCK = lib.mkDefault socket;
        programs.ssh.settings."*" = {
          IdentityAgent = lib.mkDefault socket;
          AddKeysToAgent = lib.mkOverride 900 "no";
        };
      };
  };
}
