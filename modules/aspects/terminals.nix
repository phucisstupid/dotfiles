{ den, ... }:
let
  mkDefault = name: {
    includes = [ den.aspects.terminal.${name} ];
    homeManager.home.sessionVariables.TERMINAL = name;
  };
in
{
  den.aspects.terminal = {
    default = {
      kitty = mkDefault "kitty";
      ghostty = mkDefault "ghostty";
    };
    kitty = {
      default = mkDefault "kitty";
      homeManager = {
        programs.kitty = {
          enable = true;
          settings = {
            macos_option_as_alt = "yes";
          };
        };
      };
    };

    ghostty = {
      default = mkDefault "ghostty";
      homeManager =
        { pkgs, ... }:
        {
          programs.ghostty = {
            enable = true;
            package = if pkgs.stdenv.hostPlatform.isDarwin then pkgs.ghostty-bin else pkgs.ghostty;
            settings = {
              mouse-hide-while-typing = true;
              macos-option-as-alt = true;
            };
          };
        };
    };
  };
}
