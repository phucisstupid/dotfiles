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
      fish = asDefault "fish" // {
        # Translate the system environment at build time so Fish can source it directly.
        darwin.programs.fish.useBabelfish = true;
      };
      zsh = asDefault "zsh";

      nushell.includes = [
        den.aspects.shell.nushell
        (
          { host, ... }:
          {
            includes = lib.optional ((host.class or null) == "nixos") (den.batteries.user-shell "nushell");
          }
        )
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

    fish = mkShell (
      { config, pkgs, ... }:
      let
        starship = config.programs.starship;
        starshipExe = lib.getExe starship.package;
        fishPromptInit = pkgs.runCommandLocal "starship-init.fish" { } ''
          ${starshipExe} init fish --print-full-init > "$out"
        '';
      in
      {
        # Substitute only the stock init command. Home Manager still controls
        # whether, when, and in what order the integration runs.
        options.programs.fish.interactiveShellInit = lib.mkOption {
          apply =
            if starship.extraPackages == [ ] then
              builtins.replaceStrings [ "${starshipExe} init fish | source" ] [ "source ${fishPromptInit}" ]
            else
              lib.id;
        };
        config.programs.fish = {
          enable = true;
          preferAbbrs = true;
          interactiveShellInit = ''
            set fish_greeting
            fish_vi_key_bindings
          '';
        };
      }
    );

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
