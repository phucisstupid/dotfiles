{
  den.aspects.MacBook-Air.darwin.system.defaults = {
    universalaccess = {
      reduceMotion = true; # Reduce UI motion and screen-switching animations (Accessibility > Display)
      reduceTransparency = true; # Reduce UI transparency in menu bar and windows (Accessibility > Display)
    };
    CustomUserPreferences."com.apple.AdLib".allowApplePersonalizedAdvertising = false; # Disable Apple personalized ads (Privacy & Security > Apple Advertising)
    controlcenter = {
      BatteryShowPercentage = true; # Show battery percentage in the menu bar (Control Center > Battery)
      Bluetooth = true; # Always show Bluetooth icon in the menu bar (Control Center > Bluetooth)
    };
    ".GlobalPreferences"."com.apple.mouse.scaling" = 3.0; # Set mouse tracking speed to maximum (Mouse > Tracking speed)
    trackpad = {
      Clicking = true; # Enable tap to click (Trackpad > Point & Click)
      ActuationStrength = 0; # Enable silent clicking on Force Touch trackpad (0 = silent, 1 = normal)
      TrackpadThreeFingerDrag = true; # Enable three-finger drag (Accessibility > Pointer Control > Trackpad Options)
    };
    loginwindow = {
      GuestEnabled = false; # Disable Guest account login (Users & Groups > Guest User)
      DisableConsoleAccess = true; # Disable typing ">console" at login window to open a text console
    };
    desktopservices = {
      DSDontWriteNetworkStores = true; # Prevent creating .DS_Store files on network volumes
      DSDontWriteUSBStores = true; # Prevent creating .DS_Store files on USB volumes
    };
    dock = {
      static-only = true; # Show only currently open apps in the Dock
      autohide = true; # Automatically hide and show the Dock (Desktop & Dock)
      show-recents = false; # Hide recent and suggested apps in the Dock (Desktop & Dock)
      expose-group-apps = true; # Group windows by app in Mission Control (Desktop & Dock > Mission Control)
      launchanim = false; # Disable bouncing icon animation when opening apps (Desktop & Dock)
      minimize-to-application = true; # Minimize windows into their app icon (Desktop & Dock)
      mru-spaces = false; # Stop auto-rearranging Spaces by most recent use (Desktop & Dock > Mission Control)
      autohide-delay = 0.0; # Remove hover delay before the auto-hidden Dock appears
      autohide-time-modifier = 0.0; # Remove slide animation duration when hiding or showing the Dock
    };
    finder = {
      FXPreferredViewStyle = "clmv"; # Default Finder windows to Column view
      FXDefaultSearchScope = "SCcf"; # Default Finder search to the current folder (Finder Settings > Advanced)
      _FXSortFoldersFirst = true; # Keep folders on top when sorting by name (Finder Settings > Advanced)
      _FXEnableColumnAutoSizing = true; # Auto-resize columns in Column view to fit filenames
      AppleShowAllFiles = true; # Always show hidden files in Finder
      AppleShowAllExtensions = true; # Always show all filename extensions (Finder Settings > Advanced)
      FXEnableExtensionChangeWarning = false; # Disable warning when changing a file extension (Finder Settings > Advanced)
      NewWindowTarget = "Home"; # Open new Finder windows in the Home folder (Finder Settings > General)
      CreateDesktop = false; # Hide all icons on the Desktop
      ShowStatusBar = true; # Show status bar at bottom of Finder windows (Finder > View)
      ShowPathbar = true; # Show folder path breadcrumbs at bottom of Finder windows (Finder > View)
      FXRemoveOldTrashItems = true; # Remove Trash items older than 30 days (Finder Settings > Advanced)
    };
    NSGlobalDomain = {
      AppleInterfaceStyle = "Dark"; # Enable Dark appearance mode (Appearance)
      ApplePressAndHoldEnabled = false; # Repeat held keys instead of showing accent character picker
      _HIHideMenuBar = true; # Automatically hide and show the menu bar (Control Center)
      NSWindowShouldDragOnGesture = true; # Allow dragging windows from anywhere with Ctrl+Cmd+click
      "com.apple.swipescrolldirection" = false; # Disable Natural scrolling direction (Trackpad / Mouse)
      "com.apple.trackpad.scaling" = 3.0; # Set trackpad tracking speed to maximum (Trackpad > Point & Click)
      InitialKeyRepeat = 15; # Shortest standard delay before held key repeats (225 ms; Keyboard > Delay until repeat)
      KeyRepeat = 2; # Fastest standard key repeat rate once repeating (30 ms; Keyboard > Key repeat rate)
      NSAutomaticCapitalizationEnabled = false; # Disable automatic capitalization (Keyboard > Text Input)
      NSAutomaticDashSubstitutionEnabled = false; # Disable smart dash substitution (Keyboard > Text Input)
      NSAutomaticInlinePredictionEnabled = false; # Disable inline predictive text (Keyboard > Text Input)
      NSAutomaticPeriodSubstitutionEnabled = false; # Disable adding a period with double-space (Keyboard > Text Input)
      NSAutomaticQuoteSubstitutionEnabled = false; # Disable smart quote substitution (Keyboard > Text Input)
      NSAutomaticSpellingCorrectionEnabled = false; # Disable automatic spelling correction (Keyboard > Text Input)
    };
  };
}
