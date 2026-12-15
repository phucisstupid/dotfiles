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
          "^export .*(_KEY|_TOKEN|_SECRET|PASSWORD)="
        ];
      };
    };

    programs.fzf.historyWidget.command = "";
  };
}
