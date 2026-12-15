{
  common =
    pkgs: with pkgs; [
      bash-language-server
      marksman
      nixd
      nixfmt
      ruff
      shellcheck
      shfmt
      taplo
      ty
      vscode-langservers-extracted
      yaml-language-server
    ];
}
