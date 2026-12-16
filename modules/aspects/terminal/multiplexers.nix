{
  den.aspects.multiplexer = {
    tmux.homeManager =
      {
        config,
        lib,
        options,
        pkgs,
        ...
      }:
      let
        catppuccinTmuxEnabled =
          (config.catppuccin.enable or false) && (config.catppuccin.tmux.enable or false);
      in
      {
        config = {
          programs = {
            tmux = {
              enable = true;
              terminal = "tmux-256color";
              keyMode = "vi";
              customPaneNavigationAndResize = true;
              baseIndex = 1;
              mouse = true;
              focusEvents = true;
              escapeTime = 0;
              historyLimit = 50000;
              # Run after catppuccin.tmux so @catppuccin_status_* variables exist
              # before status-right expands them with -F, battery.tmux interpolates
              # #{battery_*}, and continuum appends its auto-save hook last.
              plugins = lib.mkAfter (
                with pkgs.tmuxPlugins;
                [
                  extrakto
                  {
                    plugin = battery;
                    extraConfig = lib.optionalString catppuccinTmuxEnabled ''
                      set -g status-left ""
                      set -g status-right "#{E:@catppuccin_status_session}"
                      set -agF status-right "#{E:@catppuccin_status_battery}"
                      set -agF status-right "#{E:@catppuccin_status_date_time}"
                    '';
                  }
                  vim-tmux-navigator
                  {
                    plugin = resurrect;
                    extraConfig = ''
                      set -g @resurrect-capture-pane-contents 'on'
                      set -g @resurrect-strategy-nvim 'session'
                    '';
                  }
                  {
                    plugin = continuum;
                    extraConfig = ''
                      set -g @continuum-restore 'on'
                      set -g @continuum-save-interval '15'
                    '';
                  }
                ]
              );
              extraConfig = ''
                set -as terminal-features ",*:RGB:extkeys:usstyle:hyperlinks"
                set -s extended-keys on
                set -s extended-keys-format csi-u
                set -s set-clipboard on

                set -g allow-passthrough on
                set -ga update-environment TERM
                set -ga update-environment TERM_PROGRAM

                set -g renumber-windows on
                set -g detach-on-destroy off
                set -g status-position top
                set -g status-interval 5
                set -g display-time 4000
                set -g status-left-length 100
                set -g status-right-length 100

                bind | split-window -h -c "#{pane_current_path}"
                bind - split-window -v -c "#{pane_current_path}"
                bind c new-window -c "#{pane_current_path}"
                bind r source-file ${config.xdg.configHome}/tmux/tmux.conf \; display-message "tmux config reloaded"

                bind -T copy-mode-vi v send-keys -X begin-selection
                bind -T copy-mode-vi C-v send-keys -X rectangle-toggle
                bind -T copy-mode-vi y send-keys -X copy-selection-and-cancel
              '';
            };

            sesh = {
              enable = true;
              enableTmuxIntegration = lib.mkDefault config.programs.fzf.tmux.enableShellIntegration;
              settings = {
                dir_length = 2;
                default_session = lib.mkIf config.programs.eza.enable {
                  preview_command = "eza --all --git --icons --color=always {}";
                };
              };
            };
          };
        }
        // lib.optionalAttrs (options ? catppuccin.tmux.extraConfig) {
          catppuccin.tmux.extraConfig = ''
            set -g @catppuccin_window_status_style "rounded"
            set -g @catppuccin_window_text " #W"
            set -g @catppuccin_window_current_text " #W"
          '';
        };
      };

    zellij.homeManager.programs.zellij = {
      enable = true;
      settings.show_startup_tips = false;
    };
  };
}
