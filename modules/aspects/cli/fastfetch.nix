{ lib, ... }:
let
  module = type: key: { inherit type key; };
  colored =
    keyColor: type: key:
    module type key // { inherit keyColor; };
  custom = format: {
    type = "custom";
    inherit format;
  };
  boxTop = custom "┌──────────────────────────────────────────┐";
  boxBottom = custom "└──────────────────────────────────────────┘";
  ml4wRow =
    type: color: label:
    module type "│ {#${color}}${label}{#keys}│";
  colorRamp = [ 90 ] ++ lib.range 31 39;
  colorBar = custom (
    lib.concatMapStringsSep "  " (color: "{#${toString color}}") (
      colorRamp ++ lib.reverseList colorRamp
    )
    + " "
  );
in
{
  den.aspects.cli.fastfetch =
    lib.mapAttrs
      (_: settings: {
        homeManager.programs.fastfetch = {
          enable = true;
          inherit settings;
        };
      })
      {
        hyde = {
          display.separator = " : ";
          modules = [
            (colored "blue" "command" "  " // { text = "splash=$(hyprctl splash);echo $splash"; })
            boxTop
            (module "chassis" "  󰇺 Chassis" // { format = "{1} {2} {3}"; })
            (colored "red" "os" "  󰣇 OS" // { format = "{2}"; })
            (colored "red" "kernel" "   Kernel" // { format = "{2}"; })
            (colored "green" "packages" "  󰏗 Packages")
            (colored "green" "display" "  󰍹 Display" // { format = "{1}x{2} @ {3}Hz [{7}]"; })
            (colored "yellow" "terminal" "   Terminal")
            (colored "yellow" "wm" "  󱗃 WM" // { format = "{2}"; })
            boxBottom
            "break"
            (module "title" "  " // { format = "{6} {7} {8}"; })
            boxTop
            (colored "blue" "cpu" "   CPU" // { format = "{1} @ {7}"; })
            (colored "blue" "gpu" "  󰊴 GPU" // { format = "{1} {2}"; })
            (colored "magenta" "gpu" "   GPU Driver" // { format = "{3}"; })
            (colored "magenta" "memory" "   Memory ")
            (
              colored "red" "disk" "  󱦟 OS Age "
              // {
                folders = "/";
                format = "{days} days";
              }
            )
            (colored "red" "uptime" "  󱫐 Uptime ")
            boxBottom
            {
              type = "colors";
              paddingLeft = 2;
              symbol = "circle";
            }
            "break"
          ];
        };

        ml4w = {
          logo = {
            type = "small";
            padding.top = 1;
          };
          display.separator = " ";
          modules = [
            (module "custom" "╭───────────╮")
            (ml4wRow "title" "31" " user    " // { format = "{user-name}"; })
            (ml4wRow "title" "32" "󰇅 hname   " // { format = "{host-name}"; })
            (ml4wRow "uptime" "33" "󰅐 uptime  ")
            (ml4wRow "os" "34" "{icon} distro  ")
            (ml4wRow "kernel" "35" " kernel  ")
            (ml4wRow "wm" "36" " wm      ")
            (ml4wRow "de" "36" "󰇄 desktop ")
            (ml4wRow "terminal" "31" " term    ")
            (ml4wRow "shell" "32" " shell   ")
            (ml4wRow "cpu" "33" "󰍛 cpu     " // { showPeCoreCount = true; })
            (ml4wRow "disk" "34" "󰉉 disk    " // { folders = "/"; })
            (ml4wRow "memory" "36" " memory  ")
            (module "custom" "├───────────┤")
            (ml4wRow "colors" "39" " colors  " // { symbol = "circle"; })
            (module "custom" "╰───────────╯")
          ];
        };

        jakoolit = {
          display.separator = " 󰑃  ";
          modules = [
            "break"
            (colored "yellow" "os" " DISTRO")
            (colored "yellow" "kernel" "│ ├")
            (colored "yellow" "packages" "│ ├󰏖")
            (colored "yellow" "shell" "│ └")
            (colored "blue" "wm" " DE/WM")
            (colored "blue" "wmtheme" "│ ├󰉼")
            (colored "blue" "icons" "│ ├󰀻")
            (colored "blue" "cursor" "│ ├")
            (colored "blue" "terminalfont" "│ ├")
            (colored "blue" "terminal" "│ └")
            (colored "green" "host" "󰌢 SYSTEM")
            (colored "green" "cpu" "│ ├󰻠")
            (colored "green" "gpu" "│ ├󰻑" // { format = "{2}"; })
            (colored "green" "display" "│ ├󰍹" // { compactType = "original-with-refresh-rate"; })
            (colored "green" "memory" "│ ├󰾆")
            (colored "green" "swap" "│ ├󰓡")
            (colored "green" "uptime" "│ ├󰅐")
            (colored "green" "display" "│ └󰍹")
            (colored "magenta" "sound" " AUDIO" // { format = "{2}"; })
            (colored "magenta" "player" "│ ├󰥠")
            (colored "magenta" "media" "│ └󰝚")
            colorBar
            "break"
          ];
        };
      };
}
