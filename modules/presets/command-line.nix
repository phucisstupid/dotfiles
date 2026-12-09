{ den, ... }:
{
  den.aspects.command-line.includes = with den.aspects.cli; [
    git
    gh
    nh
    fzf
    lazygit
    eza
    zoxide
    atuin
    delta
    yazi
    bat
    btop
    carapace
    fd
    ripgrep
    pay-respects
    direnv
    mise
  ];
}
