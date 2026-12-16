{ inputs, ... }:
let
  shIncludes = [
    "dotfiles"
    "modules/**/_*.sh"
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
    };
    settings.formatter = {
      shfmt.includes = shIncludes;
      shellcheck.includes = shIncludes;
    };
  };
}
