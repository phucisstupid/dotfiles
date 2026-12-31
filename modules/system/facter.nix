{
  den.aspects.facter.nixos =
    { config, ... }:
    {
      assertions = [
        {
          assertion =
            config.system.nixos.variant_id == "installer" || config.hardware.facter.reportPath != null;
          message = ''
            Missing NixOS Facter report (`hardware.facter.reportPath` is unset).
            Generate it in your local hardware flake with `./dotfiles facter -H ${config.networking.hostName}`
            and set `hardware.facter.reportPath` there (see docs/lg-gram.md).
          '';
        }
      ];
    };
}
