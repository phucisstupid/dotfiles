{ den, ... }:
let
  asDefault = name: {
    includes = [ den.aspects.terminal.${name} ];
    homeManager.home.sessionVariables.TERMINAL = name;
  };
in
{
  den.aspects.terminal = {
    default = {
      kitty = asDefault "kitty";
      ghostty = asDefault "ghostty";
    };

    kitty.homeManager =
      { lib, pkgs, ... }:
      {
        programs.kitty = {
          enable = true;
          settings = lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
            macos_option_as_alt = "yes";
          };
        };
      };

    ghostty.homeManager =
      { lib, pkgs, ... }:
      let
        inherit (pkgs.stdenv.hostPlatform) isDarwin isLinux;
      in
      {
        programs.ghostty = {
          enable = true;
          package = lib.mkIf isDarwin pkgs.ghostty-bin;
          settings = {
            mouse-hide-while-typing = true;
            window-padding-x = 8;
            window-padding-y = 6;
            window-padding-balance = true;
            window-padding-color = "extend";
            resize-overlay = "never";
            confirm-close-surface = false;
            shell-integration-features = "no-cursor,sudo,title,ssh-env,ssh-terminfo,path";
          }
          // lib.optionalAttrs isDarwin {
            macos-option-as-alt = true;
            macos-titlebar-style = "hidden";
            font-thicken = true;
          }
          // lib.optionalAttrs isLinux {
            window-decoration = false;
          };
        };
      };
  };
}
