{ den, lib, ... }:
let
  mkShell = homeManager: {
    includes = [ den.aspects.shell ];
    inherit homeManager;
  };

  asDefault = name: {
    includes = [
      den.aspects.shell.${name}
      (den.batteries.user-shell name)
    ];
  };
in
{
  den.aspects.shell = {
    default = {
      fish = asDefault "fish";
      zsh = asDefault "zsh";

      nushell.includes = [
        den.aspects.shell.nushell
        (
          { host, ... }:
          {
            includes = lib.optional ((host.class or null) == "nixos") (den.batteries.user-shell "nushell");
          }
        )
        {
          nixos =
            { pkgs, ... }:
            {
              environment.shells = [ pkgs.nushell ];
            };
        }
        (
          { user, ... }:
          {
            # nix-darwin has no programs.nushell module.
            darwin =
              { pkgs, ... }:
              {
                environment.shells = [ pkgs.nushell ];
                users.users.${user.userName}.shell = pkgs.nushell;
              };
          }
        )
      ];
    };

    homeManager =
      { config, ... }:
      let
        themed = config.catppuccin.enable or false;
      in
      {
        home = {
          sessionPath = [ "${config.home.homeDirectory}/.local/bin" ];
          shellAliases = {
            "..." = "cd ../..";
            "...." = "cd ../../..";
          };
        };

        programs = {
          carapace.enable = true;

          starship = {
            enable = true;
            enableTransience = true;
            presets = [ "nerd-font-symbols" ];
            settings = {
              character = {
                success_symbol = "[❯](green)";
                error_symbol = "[✗](red)";
                vimcmd_symbol = if themed then "[❮](subtext1)" else "[❮](white)";
              };
              directory = {
                truncation_length = 4;
                style = if themed then "bold lavender" else "bold blue";
              };
              git_branch.style = if themed then "bold mauve" else "bold purple";
              git_metrics.disabled = false;
              direnv.disabled = false;
              battery.display = [ { threshold = 30; } ];
            };
          };
        };
      };

    zsh = mkShell (
      { pkgs, ... }:
      {
        programs.zsh = {
          enable = true;
          autocd = true;
          autosuggestion.enable = true;
          defaultKeymap = "viins";
          syntaxHighlighting.enable = true;
          plugins = [ { inherit (pkgs.zsh-fzf-tab) name src; } ];
        };
      }
    );

    fish = mkShell {
      programs.fish = {
        enable = true;
        preferAbbrs = true;
        interactiveShellInit = ''
          set fish_greeting
          fish_vi_key_bindings
        '';
      };
    };

    nushell = mkShell {
      programs.nushell = {
        enable = true;
        settings = {
          show_banner = false;
          edit_mode = "vi";
        };
      };
    };
  };
}
