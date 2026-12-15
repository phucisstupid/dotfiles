{
  config,
  den,
  inputs,
  lib,
  ...
}:
let
  flakeEntity = den.lib.resolveEntity "flake" { };
  collectFlakeFile = den.lib.policy.mkPolicy "collect-flake-file" (_: [
    (den.lib.policy.route {
      fromClass = "flake-file";
      intoClass = "flake-parts";
      path = [ ];
    })
  ]);
  aspectFlakeFileModules = den.lib.aspects.resolve "flake-parts" (
    flakeEntity
    // {
      includes = flakeEntity.includes ++ [ collectFlakeFile ];
    }
  );
  aspectInputs =
    (lib.evalModules {
      modules = [
        {
          options.inputs = lib.mkOption {
            default = { };
            type = lib.types.lazyAttrsOf lib.types.anything;
          };
        }
      ]
      ++ aspectFlakeFileModules.imports;
    }).config.inputs;
  declaredInputs = builtins.attrNames config.flake-file.inputs;
in
{
  den.classes.flake-file.description = "Flake-file options contributed by enabled aspects";

  flake-file = {
    inputs = lib.mkMerge [
      {
        flake-file.url = "github:denful/flake-file";
        den.url = "github:denful/den";
        systems.url = "github:nix-systems/default";
        flake-utils = {
          url = "github:numtide/flake-utils";
          inputs.systems.follows = "systems";
        };
      }
      aspectInputs
    ];

    write-hooks = [
      {
        index = 200;
        program =
          pkgs:
          pkgs.writeShellApplication {
            name = "sync-flake-lock";
            text = ''
              nix --extra-experimental-features "nix-command flakes" flake lock
            '';
          };
      }
    ];

    check-hooks = [
      {
        index = 200;
        program =
          pkgs:
          let
            expected = pkgs.writeText "expected-flake-inputs" (
              lib.concatMapStrings (name: "${name}\n") declaredInputs
            );
          in
          pkgs.writeShellApplication {
            name = "check-flake-lock-inputs";
            runtimeInputs = [
              pkgs.diffutils
              pkgs.jq
            ];
            text = ''
              root="$1"
              jq -r '(.nodes[.root // "root"].inputs // {}) | keys[]' "$root/flake.lock" \
                | diff -u ${expected} -
            '';
          };
      }
    ];
  };

  imports = [
    (inputs.flake-file.flakeModules.dendritic or { })
    (inputs.den.flakeModules.dendritic or { })
  ];
}
