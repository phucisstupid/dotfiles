{ self, lib, ... }:
let
  launcherSrc = lib.fileset.toSource {
    root = ../..;
    fileset = lib.fileset.unions [
      ../../dotfiles
      ../../tests/dotfiles-host.sh
    ];
  };
in
{
  perSystem =
    { pkgs, ... }:
    {
      checks = {
        dotfiles-launcher = pkgs.runCommand "dotfiles-launcher-check" { } ''
          sh -n ${launcherSrc}/dotfiles
          sh ${launcherSrc}/tests/dotfiles-host.sh
          touch "$out"
        '';
      }
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux (
        let
          lgGram =
            (self.nixosConfigurations.lg-gram.extendModules {
              modules = [
                {
                  hardware.facter.reportPath = builtins.toFile "facter.json" "{}";
                  fileSystems."/" = {
                    device = "/dev/null";
                    fsType = "ext4";
                  };
                }
              ];
            }).config;

          smokeAssertions = [
            {
              assertion = lgGram.networking.hostName == "lg-gram";
              message = "lg-gram hostName mismatch";
            }
            {
              assertion =
                builtins.elem "1.1.1.1#cloudflare-dns.com" lgGram.networking.nameservers
                && lgGram.services.resolved.enable;
              message = "lg-gram missing Cloudflare DNS-over-TLS";
            }
            {
              assertion = lgGram.services.xserver.xkb.variant == "colemak_dh";
              message = "lg-gram missing colemak_dh xkb variant";
            }
            {
              assertion = lgGram.services.interception-tools.enable && lgGram.hardware.uinput.enable;
              message = "lg-gram missing caps2esc interception-tools/uinput";
            }
            {
              assertion = lgGram.services.pipewire.enable && lgGram.boot.loader.limine.enable;
              message = "lg-gram missing pipewire or limine bootloader";
            }
            {
              assertion = lgGram.programs.hyprland.enable && !lgGram.programs.hyprland.withUWSM;
              message = "lg-gram missing native non-UWSM Hyprland";
            }
            {
              assertion = lgGram.services.greetd.enable;
              message = "lg-gram missing greetd display manager";
            }
            {
              assertion = lgGram.services.fprintd.enable && !lgGram.services.fprintd.enablePam;
              message = "lg-gram missing scoped fprintd configuration";
            }
            {
              assertion = lgGram.users.users.phuclee.isNormalUser;
              message = "lg-gram missing normal user phuclee";
            }
          ];
          failedAssertions = map (a: a.message) (
            builtins.filter (a: !a.assertion) (lgGram.assertions ++ smokeAssertions)
          );
        in
        {
          nixos-lg-gram-smoke =
            assert lib.assertMsg (
              failedAssertions == [ ]
            ) "lg-gram assertions failed:\n${builtins.concatStringsSep "\n" failedAssertions}";
            builtins.seq lgGram.system.build.toplevel.drvPath (
              pkgs.runCommand "nixos-lg-gram-smoke" { } ''
                cat > "$out" <<'EOF'
                host=${lgGram.networking.hostName}
                xkb=${lgGram.services.xserver.xkb.layout}(${lgGram.services.xserver.xkb.variant})
                nameservers=${builtins.concatStringsSep "," lgGram.networking.nameservers}
                EOF
              ''
            );
        }
      );
    };
}
