{ den, ... }:
{
  den.aspects.multiplexer = {
    tmux.homeManager =
      {
        config,
        lib,
        pkgs,
        user,
        ...
      }:
      let
        hasCatppuccin = user.hasAspect den.aspects.appearance.catppuccin;
        catppuccinTmuxEnabled = hasCatppuccin && config.catppuccin.enable && config.catppuccin.tmux.enable;
        accentName = config.catppuccin.accent or "mauve";
        accent = "#{@thm_${accentName}}";
        statusBarEnabled = user.hasAspect den.aspects.status-bar;
        dateTime = lib.optionalString (!statusBarEnabled) "  #[fg=#{@thm_fg}]%a %d %b  %H:%M";
        statusRight =
          if catppuccinTmuxEnabled then
            ''
              set -g status-right "#[fg=${accent}]#{?pane_in_mode,COPY  ,}#{?client_prefix,PREFIX  ,}#{?window_zoomed_flag,ZOOM  ,}#[fg=#{@thm_overlay_2}]#h${dateTime} "
            ''
          else if statusBarEnabled then
            # Keep tmux's default window offsets and pane title without its clock.
            ''
              set -g status-right '#{?window_bigger,[#{window_offset_x}#,#{window_offset_y}] ,}"#{=21:pane_title}"'
            ''
          else
            "set -gu status-right";
        # Piped fzf can appear as its parent shell while it has mouse reporting enabled.
        isShell = "#{m/r:^(fish|zsh|bash|sh|dash)$,#{pane_current_command}}";
        isEditorOrPicker = "#{m/ri:^[.]?(nvim(diff)?|fzf)(-wrapped)?$,#{pane_current_command}}";
        handlesNavigation = "#{||:${isEditorOrPicker},#{&&:${isShell},#{mouse_any_flag}}}";
        bindPane = key: flag: direction: ''
          bind -n -N "Focus ${direction} pane" 'C-${key}' if-shell -F '${handlesNavigation}' { send-keys 'C-${key}' } { select-pane -${flag} }
          bind -T copy-mode-vi -N "Focus ${direction} pane" 'C-${key}' select-pane -${flag}
        '';
        neovimNavigation = lib.optionalString (user.hasAspect den.aspects.editor.lazyvim) ''
          ${bindPane "h" "L" "left"}
          ${bindPane "j" "D" "lower"}
          ${bindPane "k" "U" "upper"}
          ${bindPane "l" "R" "right"}
          bind -N "Send Ctrl-L to the application" C-l send-keys C-l
        '';
        tmuxStyle = lib.optionalString catppuccinTmuxEnabled ''
          set -g status-left "#[fg=#{@thm_bg},bg=${accent},bold] #S #[default] "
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
          pkgs.coreutils
          pkgs.fzf
          pkgs.gawk
        ];
        seshBin = mkDashBin "sesh" ./_sesh.sh (
          [
            config.programs.tmux.package
            pkgs.coreutils
            pkgs.fzf
          ]
          ++ lib.optional (user.hasAspect den.aspects.cli.zoxide) pkgs.zoxide
          ++ [ (if user.hasAspect den.aspects.cli.fd then pkgs.fd else pkgs.findutils) ]
          ++ lib.optional (user.hasAspect den.aspects.cli.eza) pkgs.eza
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

              ${tmuxStyle}
              ${statusRight}
              ${neovimNavigation}

              # Only schedule hints while the client is waiting for a prefix or move key.
              set -ag status-right '#{?#{m/r:^(prefix|move)$,#{client_key_table}},#(${lib.getExe tmuxKeys} ${accentName} #{q:client_name} #{pane_id} wait #{client_key_table} #{pane_width}x#{pane_height}),}'

              bind -N "Split pane left and right" | split-window -h -c "#{pane_current_path}"
              bind -N "Split pane top and bottom" - split-window -v -c "#{pane_current_path}"
              bind -N "Create a window in the current directory" c new-window -c "#{pane_current_path}"
              bind -N "Reload tmux configuration" r source-file ${config.xdg.configHome}/tmux/tmux.conf \; display-message "tmux config reloaded"
              bind -N "Search and run tmux keybindings" ? run-shell -C "display-popup -BE -w 80% -h 70% ${lib.getExe tmuxKeys} ${accentName} #{q:client_name} #{pane_id}"
              bind -N "Choose a session or directory (sesh)" s display-popup -BE -w 80% -h 70% ${lib.getExe seshBin} pick --popup

              bind -T copy-mode-vi v send-keys -X begin-selection
              bind -T copy-mode-vi C-v send-keys -X rectangle-toggle
              bind -T copy-mode-vi y send-keys -X copy-selection-and-cancel
            '';
          };
        }
        // lib.optionalAttrs hasCatppuccin {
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
