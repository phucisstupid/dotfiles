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
              Missing NixOS Facter report at ${toString reportPath}.
              Generate and stage it with `./dotfiles facter -H ${config.networking.hostName}`,
              or set `hardware.facter.reportPath` in a local hardware flake (see docs/lg-gram.md).
            '';
          }
        ];
      };
  };
}
