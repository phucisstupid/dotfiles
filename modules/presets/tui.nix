{ den, ... }: {
  den.aspects.tui.includes = with den.aspects; [
    multiplexer.tmux
    cli.git
    cli.gh
    cli.nh
    cli.mole
    cli.fzf
    cli.lazygit
    cli.eza
    cli.zoxide
    cli.delta
    cli.yazi
    cli.bat
    cli.btop
    cli.fastfetch
    cli.fd
    cli.ripgrep
    cli.pay-respects
    cli.direnv
    cli.mise
  ];
}
