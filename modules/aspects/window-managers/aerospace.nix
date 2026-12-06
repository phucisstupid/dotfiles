{ lib, ... }: {
  den.aspects.window-manager.aerospace = {
    homeManager =
      { config, pkgs, ... }:
      let
        mod = "alt";
        terminal = config.home.sessionVariables.TERMINAL or "Terminal";
        openNewWindow = pkgs.writeShellScript "open-new-window" ''
          exec /usr/bin/osascript -l JavaScript - "$@" <<'APPKIT'
          ObjC.import("AppKit");
          ObjC.import("ApplicationServices");

          function open(args) {
            const task = $.NSTask.alloc.init;
            task.executableURL = $.NSURL.fileURLWithPath("/usr/bin/open");
            task.arguments = args;
            const error = Ref();
            if (!task.launchAndReturnError(error)) {
              throw new Error(ObjC.unwrap(error[0].localizedDescription));
            }
            task.waitUntilExit;
            if (task.terminationStatus !== 0) throw new Error("Could not open app");
          }

          function attribute(element, name) {
            const value = Ref();
            if ($.AXUIElementCopyAttributeValue(element, name, value) === 0) {
              return ObjC.castRefToObject(value[0]);
            }
          }

          function findNewWindow(element) {
            const key = ObjC.unwrap(attribute(element, "AXMenuItemCmdChar"));
            // In an Accessibility menu, modifier mask 0 means Command only.
            if (key && key.toLowerCase() === "n" &&
                ObjC.unwrap(attribute(element, "AXMenuItemCmdModifiers")) === 0 &&
                ObjC.unwrap(attribute(element, "AXEnabled"))) return element;

            const children = attribute(element, "AXChildren");
            if (children) {
              for (let i = 0; i < children.count; i++) {
                const item = findNewWindow(children.objectAtIndex(i));
                if (item) return item;
              }
            }
          }

          function run(args) {
            const [terminal] = args;
            const workspace = $.NSWorkspace.sharedWorkspace;
            let path;
            if (terminal === undefined) {
              const https = $.NSURL.URLWithString("https://example.com");
              path = ObjC.unwrap(workspace.URLForApplicationToOpenURL(https).path);
              if (!path) throw new Error("No default web browser found");
            } else {
              path = terminal.startsWith("/") ? terminal : ObjC.unwrap(workspace.fullPathForApplication(terminal));
              if (!path) throw new Error("App not found: " + terminal);
            }
            const id = ObjC.unwrap($.NSBundle.bundleWithPath(path).bundleIdentifier);
            if (!id) throw new Error("App has no bundle identifier: " + path);

            // Helium forwards the new-window request to its running process.
            if (terminal === undefined && id === "net.imput.helium") {
              open(["-n", "-a", path, "--args", "--new-window"]);
              return;
            }

            const app = $.NSRunningApplication.runningApplicationsWithBundleIdentifier(id).firstObject;
            if (app.isNil()) {
              // Let normal startup open the first window.
              open(["-a", path]);
              return;
            }

            const options = $.NSDictionary.dictionaryWithObjectForKey($(true), "AXTrustedCheckOptionPrompt");
            if (!$.AXIsProcessTrustedWithOptions(options)) {
              throw new Error("Allow Accessibility access to open a new window in " + path);
            }
            const target = $.AXUIElementCreateApplication(app.processIdentifier);
            const menu = attribute(target, "AXMenuBar");
            const item = menu && findNewWindow(menu);
            if (!item) throw new Error("No enabled Command-N menu item in " + path);
            if ($.AXUIElementPerformAction(item, "AXPress") !== 0) {
              throw new Error("Could not open a new window in " + path);
            }
            app.activateWithOptions(0);
          }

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
                  {
                    name = "${mod}-${toString n}";
                    value = "workspace ${toString n}";
                  }
                  {
                    name = "${mod}-shift-${toString n}";
                    value = "move-node-to-workspace ${toString n}";
                  }
                ]) (lib.range 1 5)
              );
              service.binding = {
                "esc" = [ "mode main" ];
                "b" = [
                  "balance-sizes"
                  "mode main"
                ];
                "r" = [
                  "flatten-workspace-tree"
                  "mode main"
                ];
                "f" = [
                  "layout floating tiling"
                  "mode main"
                ];
                "backspace" = [
                  "close-all-windows-but-current"
                  "mode main"
                ];
                "${mod}-shift-h" = [
                  "join-with left"
                  "mode main"
                ];
                "${mod}-shift-j" = [
                  "join-with down"
                  "mode main"
                ];
                "${mod}-shift-k" = [
                  "join-with up"
                  "mode main"
                ];
                "${mod}-shift-l" = [
                  "join-with right"
                  "mode main"
                ];
              };
            };
          };
        };
      };
  };
}
