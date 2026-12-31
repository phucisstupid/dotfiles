{
  den.aspects.cli.fastfetch.homeManager =
    { lib, pkgs, ... }:
    let
      inherit (pkgs.stdenv.hostPlatform) isDarwin;
      esc = builtins.fromJSON ''"\u001b"'';
      custom = format: {
        type = "custom";
        inherit format;
      };
      boxFooter = custom "${esc}[90m└────────────────────────────────────────────────────┘";
      entry = keyColor: type: key: {
        inherit type key keyColor;
      };
      hw = entry "green";
      sw = entry "yellow";
      de = entry "blue";
      sys = entry "magenta";
      osIcon = if isDarwin then "" else "";
    in
    {
      programs.fastfetch = {
        enable = true;
        settings = {
          logo = {
            type = "builtin";
            height = 15;
            width = 30;
            padding = {
              top = 5;
              left = 3;
            };
          };

          modules = [
            "break"
            (custom "${esc}[90m┌──────────────────────Hardware──────────────────────┐")
            (hw "host" "󰌢  PC")
            (hw "cpu" "│ ├󰻠 ")
            (hw "gpu" "│ ├󰍹 ")
            (hw "memory" "│ ├󰑭 ")
            (
              hw "disk" "└ └󰋊 "
              // lib.optionalAttrs isDarwin {
                folders = "/System/Volumes/Data";
              }
            )
            boxFooter

            "break"
            (custom "${esc}[90m┌──────────────────────Software──────────────────────┐")
            (sw "os" "${osIcon}  OS")
            (sw "kernel" "│ ├󰌽 ")
            (sw "bios" "│ ├󰖡 ")
            (sw "packages" "│ ├󰏗 ")
            (sw "shell" "└ └󰞷 ")
            boxFooter

            "break"
            (custom "${esc}[90m┌──────────────────────Desktop───────────────────────┐")
            (de "de" "󰧨  DE")
            (de "lm" "│ ├󰍁 ")
            (de "wm" "│ ├󱂬 ")
            (de "wmtheme" "│ ├󰉦 ")
            (de "terminal" "└ └󰆍 ")
            boxFooter

            "break"
            (custom "${esc}[90m┌─────────────────Uptime / Volume Age / DT───────────┐")
            (
              sys "disk" "  ›  Volume Age  "
              // {
                folders = "/";
                format = "{?create-time}{days} days{?}";
              }
            )
            (sys "uptime" "  ›  Uptime      ")
            (sys "datetime" "  ›  DateTime    ")
            boxFooter
            {
              type = "colors";
              paddingLeft = 2;
              symbol = "circle";
            }
          ];
        };
      };
    };
}
