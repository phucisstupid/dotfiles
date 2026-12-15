{
  den.aspects.cli.fastfetch.homeManager =
    let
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
            (hw "disk" "└ └󰋊 ")
            boxFooter

            "break"
            (custom "${esc}[90m┌──────────────────────Software──────────────────────┐")
            (sw "os" "  OS")
            (sw "kernel" "│ ├󰌽 ")
            (sw "bios" "│ ├󰖡 ")
            (sw "packages" "│ ├󰏗 ")
            (sw "shell" "└ └󰞷 ")

            "break"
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
