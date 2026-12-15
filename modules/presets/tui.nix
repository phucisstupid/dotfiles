{ den, ... }:
{
  den.aspects.tui.includes = with den.aspects; [
    multiplexer.tmux
    cli.git
    cli.gh
    cli.nh
    cli.fzf
    cli.lazygit
    cli.eza
    cli.zoxide
    cli.atuin
    cli.delta
    cli.difftastic
    cli.yazi
    cli.bat
    cli.btop
    cli.fastfetch
    cli.fd
    cli.ripgrep
    cli.jq
    cli.dust
    cli.pay-respects
    cli.direnv
    cli.mise
  ];
}
