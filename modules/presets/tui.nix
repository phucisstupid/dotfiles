{ den, ... }: {
  den.aspects.tui.includes = with den.aspects; [
    shell.fish
    editor.lazyvim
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
    cli.yazi
    cli.bat
    cli.btop
    cli.carapace
    cli.fd
    cli.ripgrep
    cli.pay-respects
    cli.direnv
    cli.mise
  ];
}
