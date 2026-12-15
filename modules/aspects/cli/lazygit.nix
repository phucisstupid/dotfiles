{
  den.aspects.cli.lazygit.homeManager =
    { pkgs, ... }:
    {
      programs.lazygit = {
        enable = true;
        settings = {
          update.method = "never";
          gui = {
            border = "rounded";
            expandFocusedSidePanel = true;
            showBottomLine = false;
            showRandomTip = false;
            nerdFontsVersion = "3";
          };
        };
      };

      programs.yazi = {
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
