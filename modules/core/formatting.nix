{ inputs, ... }:
let
  shIncludes = [
    "dotfiles"
    "tests/*.sh"
  ];
in
{
  flake-file.inputs.treefmt-nix = {
    url = "github:numtide/treefmt-nix";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  imports = [ inputs.treefmt-nix.flakeModule ];

  perSystem.treefmt = {
    programs = {
      nixfmt.enable = true;
      deadnix.enable = true;
      statix.enable = true;
      shfmt.enable = true;
      shellcheck.enable = true;
      actionlint.enable = true;
      clang-format.enable = true;
    };
    settings.formatter = {
      clang-format = {
        includes = [ "*.m" ];
        options = [ "--style={BasedOnStyle: Google, ColumnLimit: 100}" ];
      };
      shfmt.includes = shIncludes;
      shellcheck.includes = shIncludes;
    };
  };
}
