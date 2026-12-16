{
  self,
  den,
  lib,
  pkgs,
  helpers,
}:
let
  inherit (helpers)
    evalIsolatedFlake
    hasPackage
    mkSmokeCheck
    mkUnthemedTuiAssertions
    tuiUserFixture
    ;

  coveredNixosHosts = [ "lg-gram" ];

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
  phucleeHm = lgGram.home-manager.users.phuclee;

  isolatedNixosFlake = evalIsolatedFlake (
    { den, ... }:
    {
      imports = [ tuiUserFixture ];

      den = {
        hosts.x86_64-linux = {
          lg-gram-optin.users.phuclee = { };
          nixos-tui-unthemed.users.tui-user = { };
          nixos-qwerty-check.users.tui-user = { };
        };

        aspects = {
          lg-gram-optin = {
            includes = with den.aspects; [
              lg-gram
              secrets
              preservation
              (preservation.btrfs-rollback { device = "/dev/mapper/cryptroot"; })
              window-manager.niri
            ];
            phuclee.includes = with den.aspects; [
              lg-gram.phuclee
              window-manager.niri
              shell.zsh
              shell.nushell
              terminal.kitty
              multiplexer.zellij
              browser.chromium
              editor.zed-editor
              cli.bottom
              cli.jujutsu
              cli.clock-rs
              cli.navi
              app.obs-studio
              app.zathura
            ];
            nixos = {
              imports = [ self.nixosModules.lg-gram-disko ];
              hardware.facter.reportPath = builtins.toFile "facter.json" "{}";
              disko.devices.disk.main.content.partitions.luks.content.content.subvolumes."@persist" = {
                mountpoint = "/persist";
                mountOptions = [
                  "compress=zstd"
                  "noatime"
                ];
              };
              users = {
                mutableUsers = false;
                users.phuclee.hashedPasswordFile = "/persist/passwords/phuclee";
              };
            };
          };

          nixos-tui-unthemed = {
            includes = with den.aspects; [
              dns.google.opportunistic
              facter
              keyboard.dvorak
              secrets
            ];
            tui-user = {
              includes = [ den.batteries.primary-user ];
              homeManager.home.stateVersion = "26.11";
            };
            nixos = {
              system.stateVersion = "26.11";
              boot.loader.grub.device = "nodev";
              networking.networkmanager.enable = true;
              hardware.facter.reportPath = builtins.toFile "facter.json" "{}";
              fileSystems."/" = {
                device = "/dev/null";
                fsType = "ext4";
              };
            };
          };

          nixos-qwerty-check = {
            includes = with den.aspects; [
              facter
              keyboard.qwerty
            ];
            tui-user = {
              includes = [ den.batteries.primary-user ];
              homeManager.home.stateVersion = "26.11";
            };
            nixos = {
              system.stateVersion = "26.11";
              boot.loader.grub.device = "nodev";
              hardware.facter.reportPath = builtins.toFile "facter.json" "{}";
              fileSystems."/" = {
                device = "/dev/null";
                fsType = "ext4";
              };
            };
          };
        };
      };
    }
  );

  lgGramOptin = isolatedNixosFlake.nixosConfigurations.lg-gram-optin.config;
  phucleeOptinHm = lgGramOptin.home-manager.users.phuclee;

  nixosTuiEval = isolatedNixosFlake.nixosConfigurations.nixos-tui-unthemed;
  nixosTui = nixosTuiEval.config;
  nixosTuiHm = nixosTui.home-manager.users.tui-user;

  nixosQwerty = isolatedNixosFlake.nixosConfigurations.nixos-qwerty-check.config;

  mkRollbackCheck =
    rollbackArgs:
    (self.nixosConfigurations.lg-gram.extendModules {
      modules = [
        (den.lib.aspects.resolve "nixos" {
          includes = [ (den.aspects.preservation.btrfs-rollback rollbackArgs) ];
        })
        {
          hardware.facter.reportPath = builtins.toFile "facter.json" "{}";
          fileSystems."/" = {
            device = "/dev/null";
            fsType = "btrfs";
          };
          users = {
            mutableUsers = false;
            users.phuclee.hashedPasswordFile = "/persist/passwords/phuclee";
          };
        }
      ];
    }).config.assertions;

  rollbackValidDoubleDot = mkRollbackCheck {
    device = "/dev/mapper/cryptroot";
    oldRootsDir = "old..roots";
  };
  rollbackInvalidTraversal = mkRollbackCheck {
    device = "/dev/mapper/cryptroot";
    oldRootsDir = "../escape";
  };
  rollbackInvalidFailed = builtins.filter (a: !a.assertion) rollbackInvalidTraversal;
in
{
  nixos-lg-gram-smoke = mkSmokeCheck pkgs {
    name = "nixos-lg-gram-smoke";
    drvPath = lgGram.system.build.toplevel.drvPath;
    assertions = lgGram.assertions ++ [
      {
        assertion =
          lib.sort builtins.lessThan (builtins.attrNames self.nixosConfigurations)
          == lib.sort builtins.lessThan coveredNixosHosts;
        message = "Every host in nixosConfigurations must have a smoke check in modules/core/_checks-nixos.nix";
      }
      {
        assertion =
          builtins.attrNames den.hosts.x86_64-linux == coveredNixosHosts && !(den.users ? tui-user);
        message = "Production den.hosts/den.users must not contain synthetic test fixtures";
      }
      {
        assertion = lgGram.networking.hostName == "lg-gram";
        message = "lg-gram hostName mismatch";
      }
      {
        assertion =
          builtins.isString lgGram.system.stateVersion
          && lgGram.system.stateVersion != ""
          && builtins.isString phucleeHm.home.stateVersion
          && phucleeHm.home.stateVersion != "";
        message = "lg-gram stateVersion must be set per host/user";
      }
      {
        assertion = !lgGram.home-manager.overwriteBackup;
        message = "lg-gram should not silently overwrite Home Manager backups";
      }
      {
        assertion =
          phucleeHm.programs.git.settings.user.name == den.users.phuclee.fullName
          && phucleeHm.programs.git.settings.user.email == den.users.phuclee.email;
        message = "lg-gram missing user VCS metadata from den.users.phuclee";
      }
      {
        assertion =
          builtins.elem "1.1.1.1#cloudflare-dns.com" lgGram.networking.nameservers
          && lgGram.services.resolved.enable
          && lgGram.services.resolved.settings.Resolve.DNSOverTLS == "true"
          && lgGram.services.resolved.settings.Resolve.Domains == [ "~." ]
          && lgGram.services.resolved.settings.Resolve.FallbackDNS == [ ];
        message = "lg-gram missing strict Cloudflare DNS-over-TLS";
      }
      {
        assertion =
          lgGram.networking.networkmanager.dns == "none"
          && lgGram.networking.networkmanager.settings.main.systemd-resolved == false;
        message = "lg-gram NetworkManager must not push DHCP DNS into systemd-resolved";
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
        assertion = lgGram.boot.tmp.cleanOnBoot;
        message = "lg-gram missing boot.tmp.cleanOnBoot";
      }
      {
        assertion = lgGram.programs.hyprland.enable && !lgGram.programs.hyprland.withUWSM;
        message = "lg-gram missing native non-UWSM Hyprland";
      }
      {
        assertion =
          lib.hasPrefix "/nix/store/" phucleeHm.services.hypridle.settings.general.before_sleep_cmd
          && lib.hasInfix "/bin/loginctl lock-session" phucleeHm.services.hypridle.settings.general.before_sleep_cmd
          && builtins.any (
            l: lib.hasPrefix "/nix/store/" l.on-timeout && lib.hasInfix "/bin/systemctl suspend" l.on-timeout
          ) phucleeHm.services.hypridle.settings.listener;
        message = "lg-gram hypridle must invoke systemd loginctl/systemctl via Nix store paths";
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
      {
        assertion =
          hasPackage "tree-sitter" phucleeHm.programs.neovim.extraPackages
          && lib.hasInfix ''{ import = "plugins" }'' phucleeHm.xdg.configFile."nvim/lua/config/lazy.lua".text
          && phucleeHm.xdg.configFile ? "nvim/lua/plugins/colorscheme.lua";
        message = "lg-gram themed LazyVim missing tree-sitter or plugins/colorscheme wiring";
      }
    ];
    summary = ''
      host=${lgGram.networking.hostName}
      xkb=${lgGram.services.xserver.xkb.layout}(${lgGram.services.xserver.xkb.variant})
      nameservers=${builtins.concatStringsSep "," lgGram.networking.nameservers}
      dot=${lgGram.services.resolved.settings.Resolve.DNSOverTLS}
    '';
  };

  nixos-lg-gram-optin-smoke = mkSmokeCheck pkgs {
    name = "nixos-lg-gram-optin-smoke";
    drvPath = lgGramOptin.system.build.toplevel.drvPath;
    assertions = lgGramOptin.assertions ++ [
      {
        assertion =
          lgGramOptin.fileSystems."/".fsType == "btrfs"
          && lgGramOptin.fileSystems."/var/log".neededForBoot
          && lgGramOptin.fileSystems."/persist".neededForBoot
          && lgGramOptin.boot.initrd.luks.devices ? cryptroot;
        message = "lg-gram opt-in missing Disko Btrfs/LUKS filesystem setup";
      }
      {
        assertion =
          lgGramOptin.services.openssh.generateHostKeys
          && lib.hasSuffix "/sops/age/keys.txt" phucleeOptinHm.sops.age.keyFile;
        message = "lg-gram opt-in missing sops-nix via secrets.provides.to-users";
      }
      {
        assertion =
          lgGramOptin.preservation.enable
          && builtins.any (
            f: f.file == "/etc/machine-id" && f.how == "symlink" && f.inInitrd
          ) lgGramOptin.preservation.preserveAt."/persist".files
          && builtins.any (
            f:
            f.file == "/etc/ssh/ssh_host_ed25519_key" && f.how == "symlink" && f.inInitrd && !f.createLinkTarget
          ) lgGramOptin.preservation.preserveAt."/persist".files
          && builtins.any (
            d: d.directory == "/var/cache/tuigreet" && d.user == "greeter" && d.group == "greeter"
          ) lgGramOptin.preservation.preserveAt."/persist".directories;
        message = "lg-gram opt-in missing preservation entries (machine-id, ssh keys, or tuigreet cache)";
      }
      {
        assertion =
          lgGramOptin.boot.initrd.supportedFilesystems.btrfs
          && lgGramOptin.boot.initrd.systemd.services ? btrfs-rollback
          && builtins.elem "systemd-hibernate-resume.service" lgGramOptin.boot.initrd.systemd.services.btrfs-rollback.after
          && builtins.elem "systemd-cryptsetup@cryptroot.service" lgGramOptin.boot.initrd.systemd.services.btrfs-rollback.after;
        message = "lg-gram opt-in missing btrfs-rollback initrd service or ordering";
      }
      {
        assertion = builtins.all (a: a.assertion) rollbackValidDoubleDot;
        message = "btrfs-rollback should accept relative subpath containing '..' inside a filename segment";
      }
      {
        assertion =
          builtins.length rollbackInvalidFailed == 1
          && lib.hasInfix "den.aspects.preservation.btrfs-rollback" (builtins.head rollbackInvalidFailed)
          .message
          && lib.hasInfix ''without "." or ".."'' (builtins.head rollbackInvalidFailed).message;
        message = "btrfs-rollback must fail exclusively with its relative-subpath assertion on '..' traversal";
      }
      {
        assertion =
          lgGramOptin.programs.niri.enable
          && phucleeOptinHm.wayland.windowManager.niri.enable
          && phucleeOptinHm.wayland.windowManager.niri.settings.input.keyboard.xkb.variant == "colemak_dh"
          && lib.hasInfix "HYPRLAND_INSTANCE_SIGNATURE" phucleeOptinHm.services.hypridle.settings.general.after_sleep_cmd
          && lib.hasInfix "NIRI_SOCKET" phucleeOptinHm.services.hypridle.settings.general.after_sleep_cmd;
        message = "lg-gram opt-in missing niri, Colemak-DH XKB via provides.to-users, or dual-compositor hypridle dispatch";
      }
      {
        assertion =
          phucleeOptinHm.programs.zsh.enable
          && phucleeOptinHm.programs.nushell.enable
          && phucleeOptinHm.programs.kitty.enable
          && phucleeOptinHm.programs.zellij.enable
          && phucleeOptinHm.programs.chromium.enable
          && phucleeOptinHm.programs.zed-editor.enable
          && phucleeOptinHm.programs.bottom.enable
          && phucleeOptinHm.programs.jujutsu.enable
          && phucleeOptinHm.programs.clock-rs.enable
          && phucleeOptinHm.programs.navi.enable
          && phucleeOptinHm.programs.obs-studio.enable
          && phucleeOptinHm.programs.zathura.enable;
        message = "lg-gram opt-in missing alternate user aspects";
      }
    ];
    summary = ''
      host=${lgGramOptin.networking.hostName}
      optin=lg-gram-disko,secrets,preservation,btrfs-rollback,niri,zsh,nushell,kitty,zellij,chromium,zed-editor,bottom,jujutsu,clock-rs,navi,obs-studio,zathura
    '';
  };

  nixos-tui-unthemed-smoke = mkSmokeCheck pkgs {
    name = "nixos-tui-unthemed-smoke";
    drvPath = nixosTui.system.build.toplevel.drvPath;
    assertions =
      nixosTui.assertions
      ++ nixosQwerty.assertions
      ++ mkUnthemedTuiAssertions {
        label = "nixos-tui-unthemed";
        hm = nixosTuiHm;
        user = isolatedNixosFlake.den.users.tui-user;
      }
      ++ [
        {
          assertion =
            nixosTuiHm.programs.nushell.enable
            && nixosTui.users.users.tui-user.shell == nixosTuiEval.pkgs.nushell;
          message = "nixos-tui-unthemed missing shell.default.nushell login shell";
        }
        {
          assertion =
            builtins.elem "8.8.8.8#dns.google" nixosTui.networking.nameservers
            && nixosTui.services.resolved.settings.Resolve.DNSOverTLS == "opportunistic"
            && nixosTui.networking.networkmanager.dns == "systemd-resolved";
          message = "nixos-tui-unthemed missing dns.google.opportunistic configuration";
        }
        {
          assertion =
            nixosTui.services.xserver.xkb.variant == "dvorak"
            && nixosQwerty.services.xserver.xkb.layout == "us"
            && nixosQwerty.services.xserver.xkb.variant == "";
          message = "nixos-tui-unthemed missing keyboard.dvorak or keyboard.qwerty wiring";
        }
      ];
    summary = ''
      host=${nixosTui.networking.hostName}
      themed=${lib.boolToString nixosTuiHm.catppuccin.enable}
      xkb=${nixosTui.services.xserver.xkb.layout}(${nixosTui.services.xserver.xkb.variant})
      dot=${nixosTui.services.resolved.settings.Resolve.DNSOverTLS}
    '';
  };
}
