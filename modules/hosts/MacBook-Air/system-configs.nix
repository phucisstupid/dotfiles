# Best macOS settings you’ll ever need
{
  den.aspects.MacBook-Air = {
    darwin = {
      nix.enable = false; # for Determinate Nix

      homebrew = {
        enable = true;
        greedyCasks = true;

        onActivation = {
          autoUpdate = true;
          upgrade = true;
          cleanup = "uninstall";
          extraEnv.HOMEBREW_AUTO_UPDATE_SECS = "0";
        };

        taps = [
          {
            name = "lbjlaq/antigravity-manager";
            clone_target = "https://github.com/lbjlaq/Antigravity-Manager";
          }
          {
            name = "phucisstupid/tap";
            trusted = true;
          }
        ];

        casks = [
          "antigravity"
          "bruno"
          "chatgpt"
          "colemak-dh"
          "google-chrome"
          "hopper-disassembler"
          "impactor"
          "lbjlaq/antigravity-manager/antigravity-tools"
          "lookaway"
          "phucisstupid/tap/nocaps"
          "phucisstupid/tap/openaway"
          "protonvpn"
          "t3-code"
        ];
      };

      security.pam.services.sudo_local = {
        touchIdAuth = true;
        reattach = true;
      };

      system.defaults = {
        universalaccess = {
          reduceMotion = true;
          reduceTransparency = true;
        };
        CustomUserPreferences."com.apple.AdLib".allowApplePersonalizedAdvertising = false;
        controlcenter = {
          BatteryShowPercentage = true;
          Bluetooth = true;
        };
        ".GlobalPreferences"."com.apple.mouse.scaling" = 3.0;
        trackpad = {
          Clicking = true;
          ActuationStrength = 0;
          TrackpadThreeFingerDrag = true;
        };
        loginwindow = {
          GuestEnabled = false;
          DisableConsoleAccess = true;
        };
        dock = {
          static-only = true;
          autohide = true;
          show-recents = false;
          expose-group-apps = true;
          autohide-delay = 0.0;
          autohide-time-modifier = 0.0;
        };
        finder = {
          FXPreferredViewStyle = "clmv";
          FXDefaultSearchScope = "SCcf";
          _FXSortFoldersFirst = true;
          AppleShowAllFiles = true;
          AppleShowAllExtensions = true;
          NewWindowTarget = "Home";
          CreateDesktop = false;
          ShowStatusBar = true;
          ShowPathbar = true;
          FXRemoveOldTrashItems = true;
        };
        NSGlobalDomain = {
          AppleInterfaceStyle = "Dark";
          _HIHideMenuBar = true;
          NSWindowShouldDragOnGesture = true;
          "com.apple.swipescrolldirection" = false;
          "com.apple.trackpad.scaling" = 3.0;
          InitialKeyRepeat = 15;
          KeyRepeat = 2;
          NSAutomaticCapitalizationEnabled = false;
          NSAutomaticDashSubstitutionEnabled = false;
          NSAutomaticPeriodSubstitutionEnabled = false;
          NSAutomaticQuoteSubstitutionEnabled = false;
          NSAutomaticSpellingCorrectionEnabled = false;
        };
      };
      networking = {
        knownNetworkServices = [
          "Wi-Fi"
          "Ethernet Adaptor"
          "Thunderbolt Ethernet"
        ];
        dns = [
          "1.1.1.1"
          "1.0.0.1"
          "2606:4700:4700::1111"
          "2606:4700:4700::1001"
        ];
        applicationFirewall.enable = true;
      };
    };
  };
}
