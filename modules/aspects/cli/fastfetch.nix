{
  den.aspects.cli.fastfetch.homeManager =
    { ... }:
    let
      esc = builtins.fromJSON ''"\u001b"'';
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
            {
              type = "custom";
              format = "${esc}[90m┌──────────────────────Hardware──────────────────────┐";
            }
            {
              type = "host";
              key = "󰌢  PC";
              keyColor = "green";
            }
            {
              type = "cpu";
              key = "│ ├󰻠 ";
              keyColor = "green";
            }
            {
              type = "gpu";
              key = "│ ├󰍹 ";
              keyColor = "green";
            }
            {
              type = "memory";
              key = "│ ├󰑭 ";
              keyColor = "green";
            }
            {
              type = "disk";
              key = "└ └󰋊 ";
              keyColor = "green";
            }
            {
              type = "custom";
              format = "${esc}[90m└────────────────────────────────────────────────────┘";
            }

            "break"
            {
              type = "custom";
              format = "${esc}[90m┌──────────────────────Software──────────────────────┐";
            }
            {
              type = "os";
              key = "  OS";
              keyColor = "yellow";
            }
            {
              type = "kernel";
              key = "│ ├󰌽 ";
              keyColor = "yellow";
            }
            {
              type = "bios";
              key = "│ ├󰖡 ";
              keyColor = "yellow";
            }
            {
              type = "packages";
              key = "│ ├󰏗 ";
              keyColor = "yellow";
            }
            {
              type = "shell";
              key = "└ └󰞷 ";
              keyColor = "yellow";
            }

            "break"
            {
              type = "de";
              key = "󰧨  DE";
              keyColor = "blue";
            }
            {
              type = "lm";
              key = "│ ├󰍁 ";
              keyColor = "blue";
            }
            {
              type = "wm";
              key = "│ ├󱂬 ";
              keyColor = "blue";
            }
            {
              type = "wmtheme";
              key = "│ ├󰉦 ";
              keyColor = "blue";
            }
            {
              type = "terminal";
              key = "└ └󰆍 ";
              keyColor = "blue";
            }
            {
              type = "custom";
              format = "${esc}[90m└────────────────────────────────────────────────────┘";
            }

            "break"
            {
              type = "custom";
              format = "${esc}[90m┌─────────────────Uptime / Volume Age / DT───────────┐";
            }
            {
              type = "disk";
              key = "  ›  Volume Age  ";
              keyColor = "magenta";
              folders = "/";
              format = "{?create-time}{days} days{?}";
            }
            {
              type = "uptime";
              key = "  ›  Uptime      ";
              keyColor = "magenta";
            }
            {
              type = "datetime";
              key = "  ›  DateTime    ";
              keyColor = "magenta";
            }
            {
              type = "custom";
              format = "${esc}[90m└────────────────────────────────────────────────────┘";
            }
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
