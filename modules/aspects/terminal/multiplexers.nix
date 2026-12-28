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
        accentName = config.catppuccin.accent or "mauve";
        accent = "#{@thm_${accentName}}";
        # Piped fzf can appear as its parent shell while it has mouse reporting enabled.
        isShell = "#{m/r:^(fish|zsh|bash|sh|dash)$,#{pane_current_command}}";
        isEditorOrPicker = "#{m/ri:^[.]?(nvim(diff)?|fzf)(-wrapped)?$,#{pane_current_command}}";
        handlesNavigation = "#{||:${isEditorOrPicker},#{&&:${isShell},#{mouse_any_flag}}}";
        bindPane = key: flag: direction: ''
          bind -n -N "Focus ${direction} pane" 'C-${key}' if-shell -F '${handlesNavigation}' { send-keys 'C-${key}' } { select-pane -${flag} }
          bind -T copy-mode-vi -N "Focus ${direction} pane" 'C-${key}' select-pane -${flag}
        '';
        neovimNavigation = lib.optionalString config.programs.neovim.enable ''
          ${bindPane "h" "L" "left"}
          ${bindPane "j" "D" "lower"}
          ${bindPane "k" "U" "upper"}
          ${bindPane "l" "R" "right"}
          ${bindPane "\\" "l" "previous"}
          bind -N "Send Ctrl-L to the application" C-l send-keys C-l
        '';
        tmuxStyle = lib.optionalString catppuccinTmuxEnabled ''
          set -g status-left "#[fg=#{@thm_bg},bg=${accent},bold] #S #[default] "
          set -g status-right "#[fg=${accent}]#{?pane_in_mode,COPY ,}#{?client_prefix,PREFIX ,}#{?window_zoomed_flag,ZOOM ,}#[fg=#{@thm_overlay_2}]#h  #[fg=#{@thm_fg}]%a %d %b  %H:%M "
          set -g window-status-format "#[fg=#{@thm_overlay_2}] #I:#W "
          set -g window-status-current-format "#[fg=${accent},bold] #I:#W "

          set -gF pane-border-style "fg=#{@thm_overlay_0}"
          set -gF pane-active-border-style "fg=${accent}"
          set -gF message-style "bg=#{@thm_bg},fg=${accent}"
          set -gF message-command-style "#{message-style}"
          set -gF mode-style "bg=${accent},fg=#{@thm_bg}"
          set -gF clock-mode-colour "${accent}"
        '';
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
        tmuxKeys = mkDashBin "tmux-keybindings" ./_tmux-keybindings.sh [
          config.programs.tmux.package
          pkgs.fzf
          pkgs.gawk
        ];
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
            # Load the palette before styling the bar, then let Continuum add its save hook.
            plugins = lib.mkAfter (
              with pkgs.tmuxPlugins;
              [
                {
                  plugin = resurrect;
                  extraConfig = ''
                    set -g @resurrect-capture-pane-contents 'on'
                    set -g @resurrect-strategy-nvim 'session'
                  '';
                }
                {
                  plugin = continuum;
                  extraConfig = tmuxStyle + ''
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
              set -g display-time 4000

              set -g status-position top
              set -g status-interval 5
              set -g status-left-length 30
              set -g status-right-length 50
              set -g window-status-separator ""
              set -gw automatic-rename-format "#{b:pane_current_path}"
              set -g set-titles on
              set -g set-titles-string "#h:#W"

              ${neovimNavigation}

              bind -N "Split pane left and right" | split-window -h -c "#{pane_current_path}"
              bind -N "Split pane top and bottom" - split-window -v -c "#{pane_current_path}"
              bind -N "Create a window in the current directory" c new-window -c "#{pane_current_path}"
              bind -N "Reload tmux configuration" r source-file ${config.xdg.configHome}/tmux/tmux.conf \; display-message "tmux config reloaded"
              bind -N "Search all tmux keybindings" ? display-popup -BE -w 80% -h 70% ${lib.getExe tmuxKeys} ${accentName}
              bind -N "Choose a session or directory (sesh)" s display-popup -BE -w 80% -h 70% ${lib.getExe seshBin} pick --popup

              bind -T copy-mode-vi v send-keys -X begin-selection
              bind -T copy-mode-vi C-v send-keys -X rectangle-toggle
              bind -T copy-mode-vi y send-keys -X copy-selection-and-cancel
            '';
          };
        }
        // lib.optionalAttrs (options ? catppuccin.tmux.extraConfig) {
          catppuccin.tmux.extraConfig = ''
            set -g @catppuccin_status_background "#{@thm_bg}"
            set -g @catppuccin_window_status_style "none"
          '';
        };
      };

    zellij.homeManager.programs.zellij = {
      enable = true;
      settings.show_startup_tips = false;
    };
  };
}
