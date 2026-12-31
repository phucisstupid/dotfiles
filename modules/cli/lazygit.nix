{ den, ... }:
{
  den.aspects.cli.lazygit.homeManager =
    {
      lib,
      pkgs,
      user,
      ...
    }:
    {
      programs.lazygit = {
        enable = true;
        settings = {
          update.method = "never";
          gui = {
            expandFocusedSidePanel = true;
            showBottomLine = false;
            showRandomTip = false;
            nerdFontsVersion = "3";
          };
        };
      };

      programs.yazi = lib.mkIf (user.hasAspect den.aspects.cli.yazi) {
        plugins = {
          inherit (pkgs.yaziPlugins) lazygit;
        };
        keymap.mgr.prepend_keymap = [
          {
            on = [
              "g"
              "i"
            ];
            run = "plugin lazygit";
            desc = "Open lazygit";
          }
        ];
      };
    };
}
