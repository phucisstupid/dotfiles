let
  mkLayout = variant: {
    nixos = {
      services.xserver.xkb = {
        layout = "us";
        inherit variant;
      };

      console.useXkbConfig = true;
    };

    provides.to-users.homeManager =
      { lib, pkgs, ... }:
      lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
        wayland.windowManager.hyprland.settings.config.input = {
          kb_layout = "us";
          kb_variant = variant;
        };
      };
  };
in
{
  den.aspects.keyboard = {
    qwerty = mkLayout "";
    dvorak = mkLayout "dvorak";
    colemak-dh = {
      includes = [ (mkLayout "colemak_dh") ];
      darwin.homebrew.casks = [ "colemak-dh" ];

      provides.to-users.homeManager =
        {
          config,
          lib,
          pkgs,
          ...
        }:
        lib.mkIf (pkgs.stdenv.hostPlatform.isDarwin && config.programs.aerospace.enable) {
          programs.aerospace.settings.key-mapping = {
            preset = "colemak";
            key-notation-to-key-code = {
              g = "b";
              d = "g";
              h = "m";
              z = "x";
              x = "c";
              c = "d";
              b = "z";
              m = "h";
            };
          };
        };
    };

    caps2esc.nixos = {
      hardware.uinput.enable = true;
      services.interception-tools = {
        enable = true;
        udevmonConfig = ''
          - JOB: 'intercept -g "$DEVNODE" | caps2esc -m 1 | uinput -d "$DEVNODE"'
            DEVICE:
              EVENTS:
                EV_KEY: [[KEY_CAPSLOCK, KEY_ESC, KEY_LEFTCTRL, KEY_A, KEY_Z]]
        '';
      };
    };

    kanata = {
      nixos.services.kanata = {
        enable = true;
        keyboards.default = {
          extraDefCfg = "process-unmapped-keys yes";
          config = builtins.readFile ./_kanata.kbd;
        };
      };

      darwin =
        { lib, pkgs, ... }:
        let
          driver = pkgs.kanata.darwinDriver;
          managerAppDir = "/Applications/.Nix-Kanata";
          vhidDaemon = "${driver}/Library/Application Support/org.pqrs/Karabiner-DriverKit-VirtualHIDDevice/Applications/Karabiner-VirtualHIDDevice-Daemon.app/Contents/MacOS/Karabiner-VirtualHIDDevice-Daemon";
          kanataBin = lib.getExe pkgs.kanata;
          kanataConfig = pkgs.writeTextFile {
            name = "kanata-config.kbd";
            text = ''
              (defcfg
                process-unmapped-keys yes
              )

              ${builtins.readFile ./_kanata.kbd}
            '';
            checkPhase = ''
              ${kanataBin} --cfg "$target" --check --debug
            '';
          };
        in
        {
          environment.systemPackages = [ pkgs.kanata ];

          # Kanata uses the version-matched Karabiner-DriverKit-VirtualHIDDevice
          # driver (`pkgs.kanata.darwinDriver`, v6.2.0) rather than full
          # Karabiner-Elements (whose newer IPC version and karabiner_grabber
          # conflict with kanata). macOS requires DriverKit manager apps to be
          # real copies inside /Applications rather than symlinks.
          #
          # One-time manual macOS setup after `darwin-rebuild switch`:
          #   1. Activate the DriverKit system extension:
          #      sudo /Applications/.Nix-Kanata/.Karabiner-VirtualHIDDevice-Manager.app/Contents/MacOS/Karabiner-VirtualHIDDevice-Manager activate
          #      Then approve `org.pqrs.Karabiner-DriverKit-VirtualHIDDevice` in
          #      System Settings > General > Login Items & Extensions > Driver Extensions.
          #   2. Grant BOTH Input Monitoring and Accessibility permissions in
          #      System Settings > Privacy & Security to the `kanata` binary
          #      (`kanata --macos-request-permissions` or add `readlink -f $(which kanata)`).
          #      Re-grant if the Nix store path of `kanata` changes on nixpkgs updates.
          system.activationScripts.extraActivation.text = ''
            rm -rf ${managerAppDir}
            mkdir -p ${managerAppDir}
            cp -r ${driver}/Applications/.Karabiner-VirtualHIDDevice-Manager.app ${managerAppDir}
          '';

          launchd.daemons.karabiner-vhid-daemon.serviceConfig = {
            Label = "org.pqrs.Karabiner-VirtualHIDDevice-Daemon";
            ProgramArguments = [
              "/bin/sh"
              "-c"
              "/bin/wait4path ${lib.escapeShellArg vhidDaemon} && exec ${lib.escapeShellArg vhidDaemon}"
            ];
            KeepAlive = true;
            RunAtLoad = true;
            ThrottleInterval = 5;
            ProcessType = "Interactive";
            StandardOutPath = "/var/log/karabiner-vhid-daemon.log";
            StandardErrorPath = "/var/log/karabiner-vhid-daemon.log";
          };

          launchd.daemons.kanata.serviceConfig = {
            ProgramArguments = [
              "/bin/sh"
              "-c"
              "/bin/wait4path ${lib.escapeShellArg kanataBin} && exec ${lib.escapeShellArg kanataBin} --cfg ${lib.escapeShellArg "${kanataConfig}"} --no-wait"
            ];
            KeepAlive = {
              SuccessfulExit = false;
            };
            RunAtLoad = true;
            ThrottleInterval = 5;
            ProcessType = "Interactive";
            StandardOutPath = "/var/log/kanata.out.log";
            StandardErrorPath = "/var/log/kanata.err.log";
          };
        };
    };
  };
}
