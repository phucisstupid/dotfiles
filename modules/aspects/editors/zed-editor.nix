{ den, ... }:
let
  tools = import ./_tools.nix;
in
{
  den.aspects.editor.default.zed-editor = {
    includes = [ den.aspects.editor.zed-editor ];
    homeManager.programs.zed-editor.defaultEditor = true;
  };

  den.aspects.editor.zed-editor.homeManager =
    { pkgs, ... }:
    {
      programs.zed-editor = {
        enable = true;
        extraPackages = tools.common pkgs;
        extensions = [
          "nix"
          "toml"
        ];

        userSettings = {
          telemetry = {
            diagnostics = false;
            metrics = false;
          };

          vim_mode = true;
          relative_line_numbers = "enabled";
          which_key.enabled = true;
          cursor_blink = false;

          inlay_hints.enabled = true;
          indent_guides = {
            enabled = true;
            coloring = "indent_aware";
          };
          scrollbar.show = "never";
          tabs.show_diagnostics = "errors";
          git.inline_blame.enabled = true;
          terminal.blinking = "off";

          languages = {
            Nix = {
              language_servers = [
                "nixd"
                "!nil"
              ];
              formatter.external = {
                command = "nixfmt";
                arguments = [ ];
              };
            };

            Python = {
              format_on_save = "on";
              formatter.language_server.name = "ruff";
              language_servers = [
                "ty"
                "ruff"
                "!basedpyright"
                "!pyright"
                "!pylsp"
              ];
            };
          };
        };
      };
    };
}
