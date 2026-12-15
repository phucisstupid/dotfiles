{ den, ... }: {
  den.aspects.tui.includes = with den.aspects; [
    multiplexer.tmux
    cli.git
    cli.mergiraf
    cli.gh
    cli.gh-dash
    cli.nh
    cli.fzf
    cli.television
    cli.lazygit
    cli.eza
    cli.zoxide
    cli.atuin
    cli.delta
    cli.yazi
    cli.bat
    cli.btop
    cli.fastfetch
    cli.fd
    cli.ripgrep
    cli.tldr
    cli.pay-respects
    cli.direnv
    cli.mise
  ];
}
