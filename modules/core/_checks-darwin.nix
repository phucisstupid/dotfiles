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

  coveredDarwinHosts = [ "MacBook-Air" ];

  macbookAirEval = self.darwinConfigurations.MacBook-Air;
  macbookAir = macbookAirEval.config;
  wowHm = macbookAir.home-manager.users.wow;

  trustedTaps = map (t: t.name) (builtins.filter (t: t.trusted) macbookAir.homebrew.taps);

  isolatedDarwinFlake = evalIsolatedFlake (
    { den, ... }:
    {
      imports = [ tuiUserFixture ];

      den = {
        hosts.aarch64-darwin = {
          macbook-air-optin.users.wow = { };
          darwin-tui-unthemed.users.tui-user = { };
        };

        aspects = {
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
        };
      };
    }
  );

  macbookAirOptinEval = isolatedDarwinFlake.darwinConfigurations.macbook-air-optin;
  macbookAirOptin = macbookAirOptinEval.config;
  wowOptinHm = macbookAirOptin.home-manager.users.wow;

  darwinTuiEval = isolatedDarwinFlake.darwinConfigurations.darwin-tui-unthemed;
  darwinTui = darwinTuiEval.config;
  darwinTuiHm = darwinTui.home-manager.users.tui-user;
in
{
  darwin-macbook-air-smoke = mkSmokeCheck pkgs {
    name = "darwin-macbook-air-smoke";
    drvPath = macbookAirEval.system.drvPath;
    assertions = macbookAir.assertions ++ [
      {
        assertion =
          lib.sort builtins.lessThan (builtins.attrNames self.darwinConfigurations)
          == lib.sort builtins.lessThan coveredDarwinHosts;
        message = "Every host in darwinConfigurations must have a smoke check in modules/core/_checks-darwin.nix";
      }
      {
        assertion =
          builtins.attrNames den.hosts.aarch64-darwin == coveredDarwinHosts && !(den.users ? tui-user);
        message = "Production den.hosts/den.users must not contain synthetic test fixtures";
      }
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
          && macbookAir.homebrew.greedyCasks != true
          && !macbookAir.homebrew.onActivation.autoUpdate
          && !macbookAir.homebrew.onActivation.upgrade
          && macbookAir.homebrew.onActivation.cleanup == "none"
          && !(macbookAir.homebrew.onActivation.extraEnv ? HOMEBREW_AUTO_UPDATE_SECS);
        message = "MacBook-Air Homebrew activation must be reproducible and non-destructive";
      }
      {
        assertion =
          trustedTaps == [ "phucisstupid/tap" ]
          && builtins.any (t: t.name == "lbjlaq/antigravity-manager" && !t.trusted) macbookAir.homebrew.taps
          && builtins.any (
            c: c.name == "lbjlaq/antigravity-manager/antigravity-tools"
          ) macbookAir.homebrew.casks;
        message = "MacBook-Air must trust only first-party phucisstupid/tap and scope antigravity-tools via fully-qualified cask";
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
        user = isolatedDarwinFlake.den.users.tui-user;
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
