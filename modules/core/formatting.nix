{ den, inputs, ... }:
let
  shIncludes = [ "dotfiles" ];
in
{
  flake-file.inputs.treefmt-nix = {
    url = "github:numtide/treefmt-nix";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  imports = [ inputs.treefmt-nix.flakeModule ];

  den.schema.flake-parts.includes = [ den.aspects.formatting ];
  den.aspects.formatting.flake-parts.treefmt = {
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
