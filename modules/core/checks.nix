{
  self,
  den,
  lib,
  ...
}:
let
  launcherSrc = lib.fileset.toSource {
    root = ../..;
    fileset = lib.fileset.unions [
      ../../dotfiles
      ../../tests/dotfiles-host.sh
    ];
  };

  resolveAspects = class: aspects: den.lib.aspects.resolve class { includes = aspects; };

  mkSmokeCheck =
    pkgs:
    {
      name,
      assertions,
      drvPath,
      summary,
    }:
    let
      failedAssertions = map (a: a.message) (builtins.filter (a: !a.assertion) assertions);
    in
    assert lib.assertMsg (
      failedAssertions == [ ]
    ) "${name} assertions failed:\n${builtins.concatStringsSep "\n" failedAssertions}";
    builtins.seq drvPath (
      pkgs.runCommand name { } ''
        cat > "$out" <<'EOF'
        ${summary}
        EOF
      ''
    );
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
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin (
        let
          macbookAirEval = self.darwinConfigurations.MacBook-Air;
          macbookAir = macbookAirEval.config;
          wowHm = macbookAir.home-manager.users.wow;

          macbookAirOptinEval = macbookAirEval.extendModules {
            modules = [
              (resolveAspects "darwin" (
                with den.aspects;
                [
                  secrets
                ]
              ))
              {
                home-manager.users.wow = resolveAspects "homeManager" (
                  with den.aspects;
                  [
                    secrets
                    status-bar.sketchybar
                    shell.zsh
                    shell.nushell
                    terminal.kitty
                    multiplexer.zellij
                    editor.zed-editor
                    cli.bottom
                  ]
                );
              }
            ];
          };
          macbookAirOptin = macbookAirOptinEval.config;
          wowOptinHm = macbookAirOptin.home-manager.users.wow;
        in
        {
          darwin-macbook-air-smoke = mkSmokeCheck pkgs {
            name = "darwin-macbook-air-smoke";
            drvPath = macbookAirEval.system.drvPath;
            assertions = macbookAir.assertions ++ [
              {
                assertion = macbookAir.networking.hostName == "MacBook-Air";
                message = "MacBook-Air hostName mismatch";
              }
              {
                assertion = macbookAir.system.stateVersion == 7 && wowHm.home.stateVersion == "26.11";
                message = "MacBook-Air stateVersion mismatch";
              }
              {
                assertion = !macbookAir.home-manager.overwriteBackup;
                message = "MacBook-Air should not silently overwrite Home Manager backups";
              }
              {
                assertion = macbookAir.system.primaryUser == "wow";
                message = "MacBook-Air missing primaryUser wow";
              }
              {
                assertion =
                  wowHm.programs.git.settings.user.name == "phucisstupid"
                  && wowHm.programs.git.settings.user.email == "125681538+phucisstupid@users.noreply.github.com";
                message = "MacBook-Air missing user VCS metadata from den.users.wow";
              }
              {
                assertion = builtins.elem "1.1.1.1" macbookAir.networking.dns;
                message = "MacBook-Air missing Cloudflare plain DNS servers";
              }
              {
                assertion =
                  macbookAir.networking.applicationFirewall.enable
                  && macbookAir.networking.applicationFirewall.enableStealthMode;
                message = "MacBook-Air missing stealth application firewall";
              }
              {
                assertion =
                  macbookAir.security.pam.services.sudo_local.touchIdAuth
                  && macbookAir.security.pam.services.sudo_local.reattach;
                message = "MacBook-Air missing Touch ID sudo configuration";
              }
              {
                assertion =
                  !macbookAir.system.defaults.loginwindow.GuestEnabled
                  && macbookAir.system.defaults.loginwindow.DisableConsoleAccess;
                message = "MacBook-Air missing loginwindow hardening";
              }
              {
                assertion =
                  macbookAir.homebrew.enable
                  && !macbookAir.homebrew.onActivation.autoUpdate
                  && !macbookAir.homebrew.onActivation.upgrade
                  && macbookAir.homebrew.onActivation.cleanup == "none"
                  && !(macbookAir.homebrew.onActivation.extraEnv ? HOMEBREW_AUTO_UPDATE_SECS);
                message = "MacBook-Air Homebrew activation must be reproducible and non-destructive";
              }
              {
                assertion = builtins.all (
                  t: t.name != "lbjlaq/antigravity-manager" || !t.trusted
                ) macbookAir.homebrew.taps;
                message = "MacBook-Air should not grant whole-tap trust to third-party tap lbjlaq/antigravity-manager";
              }
            ];
            summary = ''
              host=${macbookAir.networking.hostName}
              stateVersion=${toString macbookAir.system.stateVersion}
              dns=${builtins.concatStringsSep "," macbookAir.networking.dns}
            '';
          };

          darwin-macbook-air-optin-smoke = mkSmokeCheck pkgs {
            name = "darwin-macbook-air-optin-smoke";
            drvPath = macbookAirOptinEval.system.drvPath;
            assertions = macbookAirOptin.assertions ++ [
              {
                assertion = lib.hasSuffix "/sops/age/keys.txt" wowOptinHm.sops.age.keyFile;
                message = "MacBook-Air opt-in missing sops age keyFile";
              }
              {
                assertion =
                  wowOptinHm.programs.sketchybar.enable
                  && wowOptinHm.programs.aerospace.settings.gaps.outer.top == 30;
                message = "MacBook-Air opt-in missing sketchybar or AeroSpace integration";
              }
              {
                assertion = wowOptinHm.programs.zsh.enable && wowOptinHm.programs.nushell.enable;
                message = "MacBook-Air opt-in missing zsh or nushell";
              }
              {
                assertion =
                  wowOptinHm.programs.kitty.enable && wowOptinHm.programs.kitty.settings.macos_option_as_alt == "yes";
                message = "MacBook-Air opt-in missing kitty configuration";
              }
              {
                assertion =
                  wowOptinHm.programs.zellij.enable
                  && wowOptinHm.programs.zed-editor.enable
                  && wowOptinHm.programs.bottom.enable;
                message = "MacBook-Air opt-in missing zellij, zed-editor, or bottom";
              }
            ];
            summary = ''
              host=${macbookAirOptin.networking.hostName}
              optin=secrets,sketchybar,zsh,nushell,kitty,zellij,zed-editor,bottom
            '';
          };
        }
      )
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
          phucleeHm = lgGram.home-manager.users.phuclee;

          lgGramOptinBase = self.nixosConfigurations.lg-gram.extendModules {
            modules = [
              self.nixosModules.lg-gram-disko
              (resolveAspects "nixos" (
                with den.aspects;
                [
                  secrets
                  preservation
                  (preservation.btrfs-rollback { device = "/dev/mapper/cryptroot"; })
                  window-manager.niri
                ]
              ))
              {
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
                home-manager.users.phuclee = resolveAspects "homeManager" (
                  with den.aspects;
                  [
                    secrets
                    window-manager.niri
                    shell.zsh
                    shell.nushell
                    terminal.kitty
                    multiplexer.zellij
                    browser.chromium
                    editor.zed-editor
                    cli.bottom
                  ]
                );
              }
            ];
          };
          lgGramOptin = lgGramOptinBase.config;
          phucleeOptinHm = lgGramOptin.home-manager.users.phuclee;

          mkRollbackCheck =
            rollbackArgs:
            (self.nixosConfigurations.lg-gram.extendModules {
              modules = [
                (resolveAspects "nixos" [
                  (den.aspects.preservation.btrfs-rollback rollbackArgs)
                ])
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
        in
        {
          nixos-lg-gram-smoke = mkSmokeCheck pkgs {
            name = "nixos-lg-gram-smoke";
            drvPath = lgGram.system.build.toplevel.drvPath;
            assertions = lgGram.assertions ++ [
              {
                assertion = lgGram.networking.hostName == "lg-gram";
                message = "lg-gram hostName mismatch";
              }
              {
                assertion = lgGram.system.stateVersion == "26.11" && phucleeHm.home.stateVersion == "26.11";
                message = "lg-gram stateVersion mismatch";
              }
              {
                assertion = !lgGram.home-manager.overwriteBackup;
                message = "lg-gram should not silently overwrite Home Manager backups";
              }
              {
                assertion =
                  phucleeHm.programs.git.settings.user.name == "phucisstupid"
                  && phucleeHm.programs.git.settings.user.email == "125681538+phucisstupid@users.noreply.github.com";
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
                message = "lg-gram opt-in missing sops-nix secrets configuration";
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
                assertion = builtins.any (a: !a.assertion) rollbackInvalidTraversal;
                message = "btrfs-rollback must reject '..' path traversal segments";
              }
              {
                assertion =
                  lgGramOptin.programs.niri.enable
                  && phucleeOptinHm.wayland.windowManager.niri.enable
                  && phucleeOptinHm.wayland.windowManager.niri.settings.input.keyboard.xkb.variant == "colemak_dh";
                message = "lg-gram opt-in missing niri or Colemak-DH XKB wiring";
              }
              {
                assertion =
                  phucleeOptinHm.programs.zsh.enable
                  && phucleeOptinHm.programs.nushell.enable
                  && phucleeOptinHm.programs.kitty.enable
                  && phucleeOptinHm.programs.zellij.enable
                  && phucleeOptinHm.programs.chromium.enable
                  && phucleeOptinHm.programs.zed-editor.enable
                  && phucleeOptinHm.programs.bottom.enable;
                message = "lg-gram opt-in missing alternate user aspects (zsh, nushell, kitty, zellij, chromium, zed-editor, bottom)";
              }
            ];
            summary = ''
              host=${lgGramOptin.networking.hostName}
              optin=lg-gram-disko,secrets,preservation,btrfs-rollback,niri,zsh,nushell,kitty,zellij,chromium,zed-editor,bottom
            '';
          };
        }
      );
    };
}
