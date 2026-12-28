{ den, ... }:
{
  den.aspects.cli.fzf.homeManager =
    { lib, user, ... }:
    let
      hasFd = user.hasAspect den.aspects.cli.fd;
      fdFiles = "fd --type f --strip-cwd-prefix --hidden --follow --exclude .git";
      fdDirs = "fd --type d --strip-cwd-prefix --hidden --follow --exclude .git";
    in
    {
      programs.fzf = {
        enable = true;
        defaultCommand = lib.mkIf hasFd fdFiles;
        defaultOptions = [
          "--height 40%"
          "--layout=reverse"
          "--border=rounded"
          "--info=inline-right"
        ];
        fileWidget = {
          command = lib.mkIf hasFd fdFiles;
          options = lib.mkIf (user.hasAspect den.aspects.cli.bat) [
            "--preview 'bat --color=always --style=numbers --line-range=:500 {}'"
          ];
        };
        changeDirWidget = {
          command = lib.mkIf hasFd fdDirs;
          options = lib.mkIf (user.hasAspect den.aspects.cli.eza) [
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
