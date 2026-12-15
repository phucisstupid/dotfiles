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
      {
        config,
        lib,
        pkgs,
        ...
      }:
      lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
        wayland.windowManager = {
          hyprland.settings = lib.mkIf config.wayland.windowManager.hyprland.enable {
            config.input = {
              kb_layout = "us";
              kb_variant = variant;
            };
          };

          niri.settings = lib.mkIf config.wayland.windowManager.niri.enable {
            input.keyboard.xkb = {
              layout = "us";
            }
            // lib.optionalAttrs (variant != "") { inherit variant; };
          };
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
  };
}
