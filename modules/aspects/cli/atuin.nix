{
  den.aspects.cli.atuin.homeManager =
    { config, lib, ... }:
    {
      programs = {
        atuin = {
          enable = true;
          settings = {
            keymap_mode = "auto";
            inline_height = 20;
            filter_mode_shell_up_key_binding = "directory";
            show_help = false;
            update_check = false;
            history_filter = [
              "^secret"
              "^export\\s+.*(_KEY|_TOKEN|_SECRET|PASSWORD)="
              "^([A-Za-z_][A-Za-z0-9_]*=\\S+\\s+)*[A-Za-z0-9_]*(_KEY|_TOKEN|_SECRET|PASSWORD)="
              "^set\\s+((-[a-zA-Z]*[gxlU][a-zA-Z]*|--(global|export|local|universal))\\s+)*(--\\s+)?[A-Za-z0-9_]*(_KEY|_TOKEN|_SECRET|PASSWORD)(\\s|=)"
            ];
          };
        };

        fzf.historyWidget.command = lib.mkIf config.programs.fzf.enable "";
      };
    };
}
