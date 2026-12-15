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
        # Translate system environment at build time instead of spawning bash via foreign-env.
        darwin.programs.fish.useBabelfish = true;
        nixos.programs.fish.useBabelfish = true;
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
      { config, pkgs, ... }:
      let
        starshipCfg = config.programs.starship;
        carapaceCfg = config.programs.carapace;
        prebuildStarshipFish = starshipCfg.enable && starshipCfg.extraPackages == [ ];

        starshipFishInit = pkgs.runCommandLocal "starship-init.fish" { } ''
          ${lib.getExe starshipCfg.package} init fish --print-full-init > "$out"
        '';

        carapaceFishInit = pkgs.runCommandLocal "carapace-init.fish" { } ''
          HOME=/homeless-shelter XDG_CONFIG_HOME=/homeless-shelter/.config \
            ${lib.getExe carapaceCfg.finalPackage} _carapace fish \
            | sed ${lib.escapeShellArg "s|/homeless-shelter/.config|${config.xdg.configHome}|g"} > "$out"
        '';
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
          carapace = {
            enable = true;
            enableFishIntegration = false;
          };

          starship = {
            enable = true;
            enableTransience = true;
            enableFishIntegration = lib.mkIf (starshipCfg.extraPackages == [ ]) false;
            presets = [ "nerd-font-symbols" ];
            settings = {
              scan_timeout = 10;
              command_timeout = 500;
              format = lib.concatStrings [
                "$username"
                "$hostname"
                "$directory"
                "$git_branch"
                "$git_state"
                "$git_status"
                "$git_metrics"
                "$jj_bookmark"
                "$nix_shell"
                "$direnv"
                "$python"
                "$nodejs"
                "$rust"
                "$golang"
                "$lua"
                "$zig"
                "$package"
                "$cmd_duration"
                "$jobs"
                "$battery"
                "$line_break"
                "$character"
              ];
              character = {
                success_symbol = "[❯](green)";
                error_symbol = "[✗](red)";
                vimcmd_symbol = "[❮](subtext1)";
              };
              directory = {
                truncation_length = 4;
                truncation_symbol = "…/";
                style = "bold lavender";
              };
              git_branch.style = "bold mauve";
              git_metrics.disabled = false;
              cmd_duration.min_time = 2000;
              nix_shell.heuristic = true;
              direnv.disabled = false;
              battery.display = [ { threshold = 30; } ];
            };
          };

          fish.interactiveShellInit = lib.mkIf config.programs.fish.enable (
            lib.concatStringsSep "\n" (
              lib.optional prebuildStarshipFish ''
                if test "$TERM" != dumb -a "$TERM" != linux
                  source ${starshipFishInit}
                  ${lib.optionalString starshipCfg.enableTransience "enable_transience"}
                end
              ''
              ++ lib.optional carapaceCfg.enable ''
                source ${carapaceFishInit}
              ''
            )
          );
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
          set -g fish_vi_force_cursor 1
          set -g fish_cursor_default block
          set -g fish_cursor_insert line
          set -g fish_cursor_replace_one underscore
          set -g fish_cursor_visual block
        '';
        shellAbbrs = {
          g = "git";
          gs = "git status -sb";
          gd = "git diff";
          ga = "git add";
          gc = "git commit";
          gp = "git push";
          gl = "git log --oneline -n 20";
          "!!" = {
            position = "anywhere";
            function = "last_history_item";
          };
        };
        functions = {
          last_history_item = "echo $history[1]";
          mkcd = {
            description = "Create a directory and switch into it";
            body = ''
              mkdir -p -- $argv[1]; and cd -- $argv[1]
            '';
          };
        };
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
