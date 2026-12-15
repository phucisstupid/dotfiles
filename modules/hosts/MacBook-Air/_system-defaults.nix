{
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
    desktopservices = {
      DSDontWriteNetworkStores = true;
      DSDontWriteUSBStores = true;
    };
    dock = {
      static-only = true;
      autohide = true;
      show-recents = false;
      expose-group-apps = true;
      launchanim = false;
      minimize-to-application = true;
      mru-spaces = false;
      autohide-delay = 0.0;
      autohide-time-modifier = 0.0;
    };
    finder = {
      FXPreferredViewStyle = "clmv";
      FXDefaultSearchScope = "SCcf";
      _FXSortFoldersFirst = true;
      _FXEnableColumnAutoSizing = true;
      AppleShowAllFiles = true;
      AppleShowAllExtensions = true;
      FXEnableExtensionChangeWarning = false;
      NewWindowTarget = "Home";
      CreateDesktop = false;
      ShowStatusBar = true;
      ShowPathbar = true;
      FXRemoveOldTrashItems = true;
    };
    NSGlobalDomain = {
      AppleInterfaceStyle = "Dark";
      ApplePressAndHoldEnabled = false;
      _HIHideMenuBar = true;
      NSWindowShouldDragOnGesture = true;
      "com.apple.swipescrolldirection" = false;
      "com.apple.trackpad.scaling" = 3.0;
      InitialKeyRepeat = 15;
      KeyRepeat = 2;
      NSAutomaticCapitalizationEnabled = false;
      NSAutomaticDashSubstitutionEnabled = false;
      NSAutomaticInlinePredictionEnabled = false;
      NSAutomaticPeriodSubstitutionEnabled = false;
      NSAutomaticQuoteSubstitutionEnabled = false;
      NSAutomaticSpellingCorrectionEnabled = false;
    };
  };
}
