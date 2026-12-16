{
  den.aspects.cli.lazygit.homeManager =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      programs = {
        lazygit = {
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

        yazi = {
          plugins = lib.mkIf config.programs.yazi.enable {
            inherit (pkgs.yaziPlugins) lazygit;
          };
          keymap = lib.mkIf config.programs.yazi.enable {
            mgr.prepend_keymap = [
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
      };
    };
}
