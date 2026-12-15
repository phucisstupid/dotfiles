{
  den.aspects.window-manager.aerospace = {
    borders.darwin.services.jankyborders = {
      enable = true;
      width = 3.0;
      hidpi = true;
    };

    homeManager =
      {
        config,
        lib,
        pkgs,
        ...
      }:
      let
        mod = "alt";
        workspaces = map toString (lib.range 1 5);
        terminal = config.home.sessionVariables.TERMINAL or "Terminal";
        openNewWindow = pkgs.runCommandCC "open-new-window" { } ''
          $CC -O2 -Wall -Wextra -fobjc-arc -framework AppKit -framework ApplicationServices \
            ${./open-new-window.m} -o "$out"
        '';
        warmUp = "${openNewWindow} --warm-up";
        floatApp = app-id: {
          "if".app-id = app-id;
          run = "layout floating";
        };
      in
      lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
        # The previous config records the launcher's immutable Nix store path.
        home.activation.warmWindowLauncher =
          lib.hm.dag.entryBetween [ "onFilesChange" ] [ "writeBoundary" ]
            ''
              if [[ ! -v oldGenPath ]] || ! grep -Fq -- "${openNewWindow}" \
                "$oldGenPath/home-files/.config/aerospace/aerospace.toml" 2>/dev/null; then
                run ${warmUp} || warnEcho "AeroSpace launcher warm-up failed" >&2
              fi
            '';

        programs.aerospace = {
          enable = true;
          launchd.enable = true;
          settings = {
            config-version = 2;

            after-startup-command = [ "exec-and-forget ${warmUp}" ];
            automatically-unhide-macos-hidden-apps = true;
            persistent-workspaces = workspaces;
            on-focus-changed = [ "move-mouse window-lazy-center" ];
            on-focused-monitor-changed = [ "move-mouse monitor-lazy-center" ];
            on-window-detected =
              map floatApp [
                "com.apple.systempreferences"
                "com.apple.calculator"
                "com.apple.archiveutility"
                "com.apple.ActivityMonitor"
                "ch.protonvpn.mac"
              ]
              ++ [
                {
                  "if".window-title-regex-substring = "^Picture[- ]in[- ]Picture$";
                  run = "layout floating";
                }
              ];
            mode = {
              main.binding = {
                "${mod}-enter" = "exec-and-forget ${openNewWindow} ${lib.escapeShellArg terminal}";
                "${mod}-shift-enter" = "exec-and-forget ${openNewWindow}";
                "${mod}-slash" = "layout tiles horizontal vertical";
                "${mod}-comma" = "layout accordion horizontal vertical";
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
                  (lib.nameValuePair "${mod}-shift-${n}" "move-node-to-workspace --focus-follows-window ${n}")
                ]) workspaces
              );
              service.binding = lib.mapAttrs (_: actions: actions ++ [ "mode main" ]) {
                esc = [ ];
                c = [ "reload-config" ];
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
