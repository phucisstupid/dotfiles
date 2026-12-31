{
  den.aspects.window-manager.aerospace = {
    darwin.system.defaults.WindowManager = {
      EnableStandardClickToShowDesktop = false;
      EnableTilingByEdgeDrag = false;
      EnableTopTilingByEdgeDrag = false;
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
        directionKeys = modifier: action: {
          "${modifier}-h" = action "left";
          "${modifier}-j" = action "down";
          "${modifier}-k" = action "up";
          "${modifier}-l" = action "right";
        };
        terminal = config.home.sessionVariables.TERMINAL or "Terminal";
        openNewWindow = pkgs.runCommandCC "open-new-window" { } ''
          $CC -O2 -fobjc-arc -framework AppKit -framework ApplicationServices \
            ${./open-new-window.m} -o "$out"
        '';
        warmUp = "${openNewWindow} --warm-up";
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
            on-focus-changed = [ "move-mouse window-lazy-center" ];
            on-focused-monitor-changed = [ "move-mouse monitor-lazy-center" ];
            mode = {
              main.binding = {
                "${mod}-enter" = "exec-and-forget ${openNewWindow} ${lib.escapeShellArg terminal}";
                "${mod}-shift-enter" = "exec-and-forget ${openNewWindow}";
                "${mod}-slash" = "layout tiles horizontal vertical";
                "${mod}-f" = "fullscreen";
                "${mod}-minus" = "resize smart -50";
                "${mod}-equal" = "resize smart +50";
                "${mod}-tab" = "workspace-back-and-forth";
                "${mod}-shift-tab" = "move-workspace-to-monitor --wrap-around next";
                "${mod}-shift-semicolon" = "mode service";
                "${mod}-shift-f" = "fullscreen --no-outer-gaps";
              }
              // directionKeys mod (direction: "focus ${direction}")
              // directionKeys "${mod}-shift" (direction: "move ${direction}")
              // lib.mergeAttrsList (
                map (n: {
                  "${mod}-${n}" = "workspace ${n}";
                  "${mod}-shift-${n}" = "move-node-to-workspace ${n}";
                }) (map toString (lib.range 1 5))
              );
              service.binding = lib.mapAttrs (_: actions: actions ++ [ "mode main" ]) (
                {
                  esc = [ ];
                  b = [ "balance-sizes" ];
                  r = [ "flatten-workspace-tree" ];
                  f = [ "layout floating tiling" ];
                  backspace = [ "close-all-windows-but-current" ];
                }
                // directionKeys "${mod}-shift" (direction: [ "join-with ${direction}" ])
              );
            };
          };
        };
      };
  };
}
