{ den, ... }:
let
  tools = import ./_tools.nix;
in
{
  den.aspects.editor.default.helix = {
    includes = [ den.aspects.editor.helix ];
    homeManager.programs.helix.defaultEditor = true;
  };

  den.aspects.editor.helix.homeManager =
    {
      lib,
      options,
      pkgs,
      ...
    }:
    {
      config = lib.mkMerge [
        {
          programs.helix = {
            enable = true;
            extraPackages = tools.common pkgs;

            settings.editor = {
              true-color = true;
              line-number = "relative";
              cursorline = true;
              bufferline = "multiple";
              color-modes = true;
              end-of-line-diagnostics = "hint";
              inline-diagnostics.cursor-line = "warning";

              cursor-shape = {
                insert = "bar";
                normal = "block";
                select = "underline";
              };

              soft-wrap.enable = true;

              indent-guides = {
                render = true;
                character = "▏";
                skip-levels = 1;
              };

              lsp = {
                display-inlay-hints = true;
                display-messages = true;
              };

              file-picker.hidden = false;

              statusline = {
                left = [
                  "mode"
                  "spinner"
                  "version-control"
                  "file-name"
                  "read-only-indicator"
                  "file-modification-indicator"
                ];
                right = [
                  "diagnostics"
                  "selections"
                  "position"
                  "file-type"
                ];
              };
            };

            languages = {
              language-server = {
                nixd.command = "nixd";
                ruff = {
                  command = "ruff";
                  args = [ "server" ];
                };
                ty = {
                  command = "ty";
                  args = [ "server" ];
                };
              };

              language = [
                {
                  name = "nix";
                  auto-format = true;
                  formatter.command = "nixfmt";
                  language-servers = [ "nixd" ];
                }
                {
                  name = "python";
                  auto-format = true;
                  formatter = {
                    command = "ruff";
                    args = [
                      "format"
                      "-"
                    ];
                  };
                  language-servers = [
                    "ty"
                    "ruff"
                  ];
                }
              ];
            };
          };
        }
        (lib.optionalAttrs (options ? catppuccin) {
          catppuccin.helix.useItalics = true;
        })
      ];
    };
}
