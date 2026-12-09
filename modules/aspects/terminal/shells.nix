{ den, ... }:
let
  mkShell = name: homeManager: {
    includes = [
      den.aspects.shell
      (den.batteries.user-shell name)
    ];
    inherit homeManager;
  };
in
{
  den.aspects.shell = {
    homeManager =
      { config, ... }:
      {
        home = {
          sessionPath = [ "${config.home.homeDirectory}/.local/bin" ];
          shellAliases = {
            "..." = "cd ../..";
            "...." = "cd ../../..";
          };
        };

        programs.starship = {
          enable = true;
          enableTransience = true;
          presets = [ "nerd-font-symbols" ];
          settings = {
            character = {
              success_symbol = "[[󰄛](green) ❯](peach)";
              error_symbol = "[[󰄛](red) ❯](peach)";
              vimcmd_symbol = "[󰄛 ❮](subtext1)";
            };
            directory = {
              truncation_length = 4;
              style = "bold lavender";
            };
            git_branch.style = "bold mauve";
            git_metrics.disabled = false;
            battery.display = [ { threshold = 30; } ];
          };
        };
      };

    zsh = mkShell "zsh" (
      { pkgs, ... }:
      {
        programs.zsh = {
          autocd = true;
          autosuggestion.enable = true;
          defaultKeymap = "viins";
          syntaxHighlighting.enable = true;
          plugins = [ { inherit (pkgs.zsh-fzf-tab) name src; } ];
        };
      }
    );

    fish = mkShell "fish" {
      programs.fish = {
        preferAbbrs = true;
        interactiveShellInit = ''
          set fish_greeting
          fish_vi_key_bindings
        '';
      };
    };

    nushell = mkShell "nushell" {
      programs.nushell.settings = {
        show_banner = false;
        edit_mode = "vi";
      };
    };
  };
}
