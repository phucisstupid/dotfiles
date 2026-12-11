{
  den.aspects.cli.fastfetch.homeManager =
    { pkgs, ... }:
    let
      upstream = pkgs.fetchurl {
        url = "https://raw.githubusercontent.com/omacom/omarchy/dfd243718edfdef9ed68b83b43bc81b75a2f04ec/etc/fastfetch/config.jsonc";
        hash = "sha256-FgpLtcenTQd1gKlXjZcCcj2dNyAMesszHpLgZMwSh1g=";
      };

      settings = pkgs.runCommand "omarchy-fastfetch.jsonc" { nativeBuildInputs = [ pkgs.jq ]; } ''
        jq '
          def native:
            (.text | split("=")[0]) as $command
            | {
                "omarchy-branding-about-cpu name": {type: "cpu"},
                version: {type: "os", key: "{icon} OS"},
                theme: {type: "colors", symbol: "circle"},
                days: {type: "disk", key: "󱦟 Volume age", folders: "/", format: "{?create-time}{days} days{?}"},
                up: {type: "uptime"}
              }[$command] as $module
            | select($module != null)
            | del(.text) + $module;

          del(.logo.type, .logo.source, .logo.color)
          | .modules |= map(
              if type != "object" then .
              elif .type == "command" then native
              elif .type == "gpu" then del(.detectionMethod)
              elif .type == "custom" then .format |= sub("Age / Uptime / Update"; "─Volume Age / Uptime─")
              else .
              end
            )
        ' ${upstream} > "$out"
      '';
    in
    {
      programs.fastfetch.enable = true;
      xdg.configFile."fastfetch/config.jsonc".source = settings;
    };
}
