{ den, ... }: {
  den.aspects.tui =
    {
      flavor ? "mocha",
      accent ? "mauve",
    }:
    {
      includes = with den.aspects; [
        shell.fish
        (appearance.theme {
          name = "catppuccin";
          inherit flavor accent;
        })
        (appearance.font {
          name = "Maple Mono NF";
          size = 17;
          package = pkgs: pkgs.maple-mono.NF;
        })
        editor.lazyvim
        multiplexer.tmux
        cli.spotify-player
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
    };
}
