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
  den.aspects.cli.yazi.homeManager =
    { pkgs, ... }:
    {
      programs.yazi = {
        enable = true;
        extraPackages = [ pkgs.ouch ];
        plugins = {
          git = {
            package = pkgs.yaziPlugins.git;
            setup = true;
            settings.order = 1500;
          };
          full-border = {
            package = pkgs.yaziPlugins.full-border;
            setup = true;
          };
          inherit (pkgs.yaziPlugins)
            mount
            chmod
            toggle-pane
            smart-enter
            smart-filter
            smart-paste
            jump-to-char
            ouch
            ;
        };
        settings = {
          mgr = {
            show_hidden = true;
            ratio = [
              1
              3
              4
            ];
            linemode = "size";
            show_symlink = true;
          };
          preview = {
            max_width = 1500;
            max_height = 1500;
          };
          plugin = {
            prepend_fetchers = map gitFetcher [
              "*"
              "*/"
            ];
            prepend_previewers = [
              {
                mime = "application/{*zip,tar,bzip2,7z*,rar,xz,zstd,java-archive}";
                run = "ouch";
              }
            ];
          };
        };
        keymap.mgr.prepend_keymap = [
          (pluginKey "T" "toggle-pane max-preview")
          (pluginKey "M" "mount")
          (pluginKey "l" "smart-enter")
          (pluginKey [ "c" "m" ] "chmod")
          (pluginKey "F" "smart-filter")
          (pluginKey "p" "smart-paste")
          (pluginKey "f" "jump-to-char")
          (pluginKey "C" "ouch")
        ];
      };
    };
}
