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

  evalDenHost =
    host:
    host.instantiate {
      modules = [
        host.mainModule
        { nixpkgs.hostPlatform = lib.mkDefault host.system; }
      ];
    };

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

  hasPackage = name: packages: builtins.elem name (map (p: p.pname or p.name) packages);

  mkUnthemedTuiAssertions =
    {
      label,
      hm,
      user,
    }:
    [
      {
        assertion = !hm.catppuccin.enable;
        message = "${label} should have catppuccin disabled by default";
      }
      {
        assertion =
          hm.programs.neovim.enable
          && hasPackage "tree-sitter" hm.programs.neovim.extraPackages
          && !(lib.hasInfix ''{ import = "plugins" }'' hm.xdg.configFile."nvim/lua/config/lazy.lua".text)
          && !(hm.xdg.configFile ? "nvim/lua/plugins/colorscheme.lua");
        message = "${label} LazyVim must omit lua/plugins import and colorscheme.lua when unthemed";
      }
      {
        assertion =
          hm.programs.starship.settings.character.vimcmd_symbol == "[❮](white)"
          && hm.programs.starship.settings.directory.style == "bold blue"
          && hm.programs.starship.settings.git_branch.style == "bold purple";
        message = "${label} Starship must fall back to ANSI colors when unthemed";
      }
      {
        assertion =
          hm.programs.git.settings.user.name == user.fullName
          && hm.programs.git.settings.user.email == user.email
          && hm.programs.jujutsu.enable
          && hm.programs.jujutsu.settings.user.name == user.fullName
          && hm.programs.jujutsu.settings.user.email == user.email;
        message = "${label} missing VCS identity propagation to git/jujutsu";
      }
      {
        assertion = lib.hasSuffix "/sops/age/keys.txt" hm.sops.age.keyFile;
        message = "${label} missing Home Manager sops-nix via secrets.provides.to-users";
      }
      {
        assertion = hm.programs.bottom.enable;
        message = "${label} missing cli.bottom (verifies zero-IFD with global catppuccin module disabled)";
      }
    ];
in
{
  # Synthetic check-only Den user and hosts (`intoAttr = [ ]` keeps them out of
  # flake outputs / `nix flake show` while exercising Den's real host/user and
  # `provides.to-users` resolution pipeline).
  den = {
    users.tui-user = import ../users/_identity.nix { inherit lib; };

    hosts = {
      aarch64-darwin = {
        macbook-air-optin = {
          intoAttr = [ ];
          users.wow = { };
        };
        darwin-tui-unthemed = {
          intoAttr = [ ];
          users.tui-user = { };
        };
      };

      x86_64-linux = {
        lg-gram-optin = {
          intoAttr = [ ];
          users.phuclee = { };
        };
        nixos-tui-unthemed = {
          intoAttr = [ ];
          users.tui-user = { };
        };
        nixos-qwerty-check = {
          intoAttr = [ ];
          users.tui-user = { };
        };
      };
    };

    aspects = {
      tui-user.includes = with den.aspects; [
        tui
        shell.default.nushell
        editor.default.lazyvim
        cli.jujutsu
        cli.bottom
      ];

      macbook-air-optin = {
        includes = with den.aspects; [
          MacBook-Air
          secrets
        ];
        wow.includes = with den.aspects; [
          MacBook-Air.wow
          status-bar.sketchybar
          shell.zsh
          shell.nushell
          terminal.kitty
          multiplexer.zellij
          editor.zed-editor
          cli.bottom
          cli.jujutsu
          cli.clock-rs
          cli.navi
          app.zathura
        ];
      };

      darwin-tui-unthemed = {
        includes = with den.aspects; [
          dns.google.opportunistic
          secrets
        ];
        tui-user = {
          includes = [ den.batteries.primary-user ];
          homeManager.home.stateVersion = "26.11";
        };
        darwin = {
          nix.enable = false;
          networking.knownNetworkServices = [ "Wi-Fi" ];
          system.stateVersion = 7;
        };
      };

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

          macbookAirOptinEval = evalDenHost den.hosts.aarch64-darwin.macbook-air-optin;
          macbookAirOptin = macbookAirOptinEval.config;
          wowOptinHm = macbookAirOptin.home-manager.users.wow;

          darwinTuiEval = evalDenHost den.hosts.aarch64-darwin.darwin-tui-unthemed;
          darwinTui = darwinTuiEval.config;
          darwinTuiHm = darwinTui.home-manager.users.tui-user;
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
                assertion =
                  builtins.isInt macbookAir.system.stateVersion
                  && macbookAir.system.stateVersion > 0
                  && builtins.isString wowHm.home.stateVersion
                  && wowHm.home.stateVersion != "";
                message = "MacBook-Air stateVersion must be set per host/user";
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
                  wowHm.programs.git.settings.user.name == den.users.wow.fullName
                  && wowHm.programs.git.settings.user.email == den.users.wow.email;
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
                assertion =
                  lib.hasInfix ''tap "lbjlaq/antigravity-manager", "https://github.com/lbjlaq/Antigravity-Manager"'' macbookAir.homebrew.brewfile
                  && !(lib.hasInfix ''tap "lbjlaq/antigravity-manager", "https://github.com/lbjlaq/Antigravity-Manager", trusted: true'' macbookAir.homebrew.brewfile)
                  && lib.hasInfix ''tap "phucisstupid/tap", trusted: true'' macbookAir.homebrew.brewfile
                  && lib.hasInfix ''cask "lbjlaq/antigravity-manager/antigravity-tools", trusted: true'' macbookAir.homebrew.brewfile;
                message = "MacBook-Air Brewfile must scope trust to antigravity-tools without trusting lbjlaq/antigravity-manager tap";
              }
              {
                assertion =
                  hasPackage "tree-sitter" wowHm.programs.neovim.extraPackages
                  && lib.hasInfix ''{ import = "plugins" }'' wowHm.xdg.configFile."nvim/lua/config/lazy.lua".text
                  && wowHm.xdg.configFile ? "nvim/lua/plugins/colorscheme.lua";
                message = "MacBook-Air themed LazyVim missing tree-sitter or plugins/colorscheme wiring";
              }
              {
                assertion =
                  builtins.length wowHm.programs.atuin.settings.history_filter >= 4
                  && builtins.any (lib.hasInfix "(--\\s+)?") wowHm.programs.atuin.settings.history_filter;
                message = "MacBook-Air Atuin history_filter missing inline/Fish secret rules";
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
                message = "MacBook-Air opt-in missing sops age keyFile via secrets.provides.to-users";
              }
              {
                assertion =
                  wowOptinHm.programs.sketchybar.enable
                  && wowOptinHm.programs.aerospace.settings.gaps.outer.top == 30
                  && wowOptinHm.programs.aerospace.settings.key-mapping.preset == "colemak";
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
                  && wowOptinHm.programs.bottom.enable
                  && wowOptinHm.programs.jujutsu.enable
                  && wowOptinHm.programs.clock-rs.enable
                  && wowOptinHm.programs.navi.enable
                  && wowOptinHm.programs.zathura.enable;
                message = "MacBook-Air opt-in missing alternate user aspects";
              }
            ];
            summary = ''
              host=${macbookAirOptin.networking.hostName}
              optin=secrets,sketchybar,zsh,nushell,kitty,zellij,zed-editor,bottom,jujutsu,clock-rs,navi,zathura
            '';
          };

          darwin-tui-unthemed-smoke = mkSmokeCheck pkgs {
            name = "darwin-tui-unthemed-smoke";
            drvPath = darwinTuiEval.system.drvPath;
            assertions =
              darwinTui.assertions
              ++ mkUnthemedTuiAssertions {
                label = "darwin-tui-unthemed";
                hm = darwinTuiHm;
                user = den.users.tui-user;
              }
              ++ [
                {
                  assertion =
                    darwinTuiHm.programs.nushell.enable
                    && darwinTui.users.users.tui-user.shell == darwinTuiEval.pkgs.nushell;
                  message = "darwin-tui-unthemed missing shell.default.nushell login shell";
                }
                {
                  assertion = builtins.elem "8.8.8.8" darwinTui.networking.dns;
                  message = "darwin-tui-unthemed missing dns.google.opportunistic servers";
                }
              ];
            summary = ''
              host=${darwinTui.networking.hostName}
              themed=${lib.boolToString darwinTuiHm.catppuccin.enable}
              dns=${builtins.concatStringsSep "," darwinTui.networking.dns}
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

          lgGramOptin = (evalDenHost den.hosts.x86_64-linux.lg-gram-optin).config;
          phucleeOptinHm = lgGramOptin.home-manager.users.phuclee;

          nixosTuiEval = evalDenHost den.hosts.x86_64-linux.nixos-tui-unthemed;
          nixosTui = nixosTuiEval.config;
          nixosTuiHm = nixosTui.home-manager.users.tui-user;

          nixosQwerty = (evalDenHost den.hosts.x86_64-linux.nixos-qwerty-check).config;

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
                assertion = lgGram.networking.hostName == "lg-gram";
                message = "lg-gram hostName mismatch";
              }
              {
                assertion =
                  builtins.isString lgGram.system.stateVersion
                  && lgGram.system.stateVersion != ""
                  && phucleeHm.home.stateVersion == lgGram.system.stateVersion;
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
                user = den.users.tui-user;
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
      );
    };
}
