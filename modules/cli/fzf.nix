{ den, ... }:
{
  den.aspects.cli.fzf.homeManager =
    { lib, user, ... }:
    let
      hasFd = user.hasAspect den.aspects.cli.fd;
      fdCommand =
        type: lib.mkIf hasFd "fd --type ${type} --strip-cwd-prefix --hidden --follow --exclude .git";
    in
    {
      programs.fzf = {
        enable = true;
        defaultCommand = fdCommand "f";
        defaultOptions = [
          "--layout=reverse"
          "--border=rounded"
          "--info=inline-right"
        ];
        fileWidget = {
          command = fdCommand "f";
          options = lib.mkIf (user.hasAspect den.aspects.cli.bat) [
            "--preview 'bat --color=always --style=numbers --line-range=:500 {}'"
          ];
        };
        changeDirWidget = {
          command = fdCommand "d";
          options = lib.mkIf (user.hasAspect den.aspects.cli.eza) [
            "--preview 'eza --tree --color=always --icons=always --level=2 {} | head -200'"
          ];
        };
        tmux = lib.mkIf (user.hasAspect den.aspects.multiplexer.tmux) {
          enableShellIntegration = true;
          shellIntegrationOptions = [ "-p 80%,60%" ];
        };
      };
    };
}
