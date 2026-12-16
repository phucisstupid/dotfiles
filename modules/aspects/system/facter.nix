{ lib, ... }:
{
  den.aspects.facter = reportPath: {
    nixos =
      { config, ... }:
      {
        hardware.facter.reportPath = lib.mkIf (builtins.pathExists reportPath) (lib.mkDefault reportPath);
        assertions = [
          {
            assertion = config.hardware.facter.reportPath != null;
            message = ''
              Missing NixOS Facter report (`hardware.facter.reportPath` is unset and ${toString reportPath} does not exist).
              Generate it in your local hardware flake with `./dotfiles facter -H ${config.networking.hostName}`
              and set `hardware.facter.reportPath` there (see docs/lg-gram.md).
            '';
          }
        ];
      };
  };
}
