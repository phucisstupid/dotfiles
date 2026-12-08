{ lib, ... }:
{
  den.aspects.lg-gram.nixos = {
    boot = {
      loader.limine.enable = true;
      tmp.cleanOnBoot = lib.mkDefault true;
    };

    networking.networkmanager.enable = true;

    security.rtkit.enable = true;
    services.pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
    };

    hardware.bluetooth = {
      enable = true;
      powerOnBoot = false;
    };
  };
}
