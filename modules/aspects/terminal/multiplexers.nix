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
        dash = lib.getExe pkgs.dash;
        mkDashBin =
          name: script: extraPath:
          pkgs.writeTextFile {
            inherit name;
            destination = "/bin/${name}";
            executable = true;
            meta.mainProgram = name;
            text = ''
              #!${dash}
              if [ "''${PATH+set}" = set ]; then
                export TMUX_SCRIPT_ORIG_PATH="$PATH"
              fi
              export PATH="${lib.makeBinPath extraPath}''${PATH:+:$PATH}"
              export TMUX_SCRIPT_SELF="$0"
              exec ${dash} ${script} "$@"
            '';
          };
        tmuxBattery = "${dash} ${./_tmux-battery.sh}";
        tmuxExtrakto = mkDashBin "tmux-extrakto" ./_tmux-extrakto.sh (
          [
            config.programs.tmux.package
            pkgs.coreutils
            pkgs.fzf
            pkgs.gawk
          ]
          ++ lib.optional pkgs.stdenv.hostPlatform.isLinux pkgs.wl-clipboard
        );
        seshBin = mkDashBin "sesh" ./_sesh.sh (
          [
            config.programs.tmux.package
            pkgs.coreutils
            pkgs.fzf
          ]
          ++ lib.optional config.programs.zoxide.enable pkgs.zoxide
          ++ lib.optional config.programs.fd.enable pkgs.fd
          ++ lib.optional (!config.programs.fd.enable) pkgs.findutils
          ++ lib.optional config.programs.eza.enable pkgs.eza
        );
      in
      {
        config = {
          home = {
            packages = [ seshBin ];
            shellAliases.s = "sesh";
          };

          programs.tmux = {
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
            # before status-right expands them with -F, and before continuum
            # appends its auto-save hook to status-right.
            plugins = lib.mkAfter (
              with pkgs.tmuxPlugins;
              [
                {
                  plugin = vim-tmux-navigator;
                  extraConfig = lib.optionalString catppuccinTmuxEnabled ''
                    set -g status-left ""
                    set -g status-right "#{E:@catppuccin_status_session}"
                    set -agF status-right "#{E:@catppuccin_status_battery}"
                    set -agF status-right "#{E:@catppuccin_status_date_time}"
                  '';
                }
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
              bind Tab run-shell -b "${lib.getExe config.programs.tmux.package} display-popup -c '#{client_name}' -E -w 80% -h 70% -T ' extrakto ' ${lib.getExe tmuxExtrakto} pick '#{pane_id}'"
              bind s display-popup -E -w 80% -h 70% -T " sesh " ${lib.getExe seshBin} pick --popup

              bind -T copy-mode-vi v send-keys -X begin-selection
              bind -T copy-mode-vi C-v send-keys -X rectangle-toggle
              bind -T copy-mode-vi y send-keys -X copy-selection-and-cancel
            '';
          };
        }
        // lib.optionalAttrs (options ? catppuccin.tmux.extraConfig) {
          catppuccin.tmux.extraConfig = ''
            set -g @catppuccin_window_status_style "rounded"
            set -g @catppuccin_window_text " #W"
            set -g @catppuccin_window_current_text " #W"
            set -g @catppuccin_battery_icon "#{l:#(${tmuxBattery} icon)} "
            set -g @catppuccin_battery_text " #{l:#(${tmuxBattery} pct)}"
          '';
        };
      };

    zellij.homeManager.programs.zellij = {
      enable = true;
      settings.show_startup_tips = false;
    };
  };
}
