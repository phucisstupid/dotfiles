_:
let
  gitFetcher = url: {
    inherit url;
    run = "git";
    group = "git";
  };
  pluginKey = on: plugin: {
    inherit on;
    run = "plugin ${plugin}";
  };
in
{
  den.aspects.cli.yazi.homeManager = { pkgs, ... }: {
    programs.yazi = {
      enable = true;
      plugins = {
        inherit (pkgs.yaziPlugins)
          git
          mount
          chmod
          toggle-pane
          smart-enter
          ;
      };
      initLua = ''
        require("git"):setup {
         order = 1500,
        }
      '';
      settings = {
        mgr.show_hidden = true;
        preview = {
          max_width = 1500;
          max_height = 1500;
        };
        plugin.prepend_fetchers = [
          (gitFetcher "*")
          (gitFetcher "*/")
        ];
      };
      keymap.mgr.prepend_keymap = [
        (pluginKey "T" "toggle-pane max-preview")
        (pluginKey "M" "mount")
        (pluginKey "l" "smart-enter")
        (pluginKey [ "c" "m" ] "chmod")
      ];
    };
  };
}
