let
  secretVar = "[A-Za-z0-9_]*(_KEY|_TOKEN|_SECRET|PASSWORD)";
in
{
  den.aspects.cli.atuin.homeManager = {
    programs.atuin = {
      enable = true;
      settings = {
        keymap_mode = "auto";
        inline_height = 20;
        filter_mode_shell_up_key_binding = "directory";
        show_help = false;
        update_check = false;
        history_filter = [
          "^secret"
          ''\b${secretVar}=''
          ''^set\s+(-\S*\s+)*${secretVar}\s''
        ];
      };
    };

    programs.fzf.historyWidget.command = "";
  };
}
