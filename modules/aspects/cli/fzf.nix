{
  den.aspects.cli.fzf.homeManager =
    { config, lib, ... }:
    let
      fdFiles = "fd --type f --strip-cwd-prefix --hidden --follow --exclude .git";
      fdDirs = "fd --type d --strip-cwd-prefix --hidden --follow --exclude .git";
    in
    {
      programs.fzf = {
        enable = true;
        defaultCommand = lib.mkIf config.programs.fd.enable fdFiles;
        defaultOptions = [
          "--height 40%"
          "--layout=reverse"
          "--border=rounded"
          "--info=inline-right"
          "--marker='*'"
          "--pointer='▶'"
          "--prompt='❯ '"
        ];
        fileWidget = {
          command = lib.mkIf config.programs.fd.enable fdFiles;
          options = lib.mkIf config.programs.bat.enable [
            "--preview 'bat --color=always --style=numbers --line-range=:500 {}'"
          ];
        };
        changeDirWidget = {
          command = lib.mkIf config.programs.fd.enable fdDirs;
          options = lib.mkIf config.programs.eza.enable [
            "--preview 'eza --tree --color=always --icons=always --level=2 {} | head -200'"
          ];
        };
        tmux = {
          enableShellIntegration = true;
          shellIntegrationOptions = [ "-p 80%,60%" ];
        };
      };
    };
}
