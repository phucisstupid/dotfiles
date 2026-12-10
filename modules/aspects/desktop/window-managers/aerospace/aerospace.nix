{ lib, ... }: {
  den.aspects.window-manager.aerospace = {
    homeManager =
      { config, pkgs, ... }:
      let
        mod = "alt";
        terminal = config.home.sessionVariables.TERMINAL or "Terminal";
        openNewWindow = pkgs.writeShellScript "open-new-window" ''
          exec /usr/bin/osascript -l JavaScript - "$@" <<'APPKIT'
          ${builtins.readFile ./open-new-window.js}
          APPKIT
        '';
        openTerminal =
          if terminal == "ghostty" then
            ''/usr/bin/open -a ghostty "$HOME"''
          else
            "${openNewWindow} ${lib.escapeShellArg terminal}";
      in
      lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
        # Ghostty handles opening a directory in the running instance.
        programs.ghostty.settings.macos-dock-drop-behavior = lib.mkIf (terminal == "ghostty") "new-window";
        programs.aerospace = {
          enable = true;
          launchd.enable = true;
          settings = {
            config-version = 2;

            # colemak-dh
            key-mapping = {
              preset = "colemak";
              key-notation-to-key-code = {
                g = "b";
                d = "g";
                h = "m";
                z = "x";
                x = "c";
                c = "d";
                b = "z";
                m = "h";
              };
            };

            default-root-container-layout = "tiles";
            default-root-container-orientation = "auto";
            automatically-unhide-macos-hidden-apps = true;
            on-focus-changed = [ "move-mouse window-lazy-center" ];
            on-focused-monitor-changed = [ "move-mouse monitor-lazy-center" ];
            gaps = {
              inner = {
                horizontal = 0;
                vertical = 0;
              };
              outer = {
                left = 0;
                bottom = 0;
                right = 0;
                top = lib.mkDefault 0;
              };
            };
            mode = {
              main.binding = {
                "${mod}-enter" = "exec-and-forget ${openTerminal}";
                "${mod}-shift-enter" = "exec-and-forget ${openNewWindow}";
                "${mod}-slash" = "layout tiles horizontal vertical";
                "${mod}-f" = "fullscreen";
                "${mod}-h" = "focus left";
                "${mod}-j" = "focus down";
                "${mod}-k" = "focus up";
                "${mod}-l" = "focus right";
                "${mod}-shift-h" = "move left";
                "${mod}-shift-j" = "move down";
                "${mod}-shift-k" = "move up";
                "${mod}-shift-l" = "move right";
                "${mod}-minus" = "resize smart -50";
                "${mod}-equal" = "resize smart +50";
                "${mod}-tab" = "workspace-back-and-forth";
                "${mod}-shift-tab" = "move-workspace-to-monitor --wrap-around next";
                "${mod}-shift-semicolon" = "mode service";
                "${mod}-shift-f" = "fullscreen --no-outer-gaps";
              }
              // builtins.listToAttrs (
                builtins.concatMap (n: [
                  (lib.nameValuePair "${mod}-${n}" "workspace ${n}")
                  (lib.nameValuePair "${mod}-shift-${n}" "move-node-to-workspace ${n}")
                ]) (map toString (lib.range 1 5))
              );
              service.binding = lib.mapAttrs (_: actions: actions ++ [ "mode main" ]) {
                esc = [ ];
                b = [ "balance-sizes" ];
                r = [ "flatten-workspace-tree" ];
                f = [ "layout floating tiling" ];
                backspace = [ "close-all-windows-but-current" ];
                "${mod}-shift-h" = [ "join-with left" ];
                "${mod}-shift-j" = [ "join-with down" ];
                "${mod}-shift-k" = [ "join-with up" ];
                "${mod}-shift-l" = [ "join-with right" ];
              };
            };
          };
        };
      };
  };
}
