{
  den,
  inputs,
  ...
}:
{
  den.aspects.app.spotify = {
    flake-file.inputs.spicetify-nix = {
      url = "github:Gerg-L/spicetify-nix";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        systems.follows = "systems";
      };
    };

    includes = [ (den.batteries.unfree [ "spotify" ]) ];

    homeManager =
      {
        config,
        lib,
        pkgs,
        ...
      }:
      let
        spicePkgs = inputs.spicetify-nix.legacyPackages.${pkgs.stdenv.hostPlatform.system};
        themed = config.catppuccin.enable or false;
      in
      {
        imports = [ inputs.spicetify-nix.homeManagerModules.spicetify ];
        programs.spicetify = {
          enable = true;
          theme = lib.mkIf themed (lib.mkDefault spicePkgs.themes.catppuccin);
          colorScheme = lib.mkIf themed (lib.mkDefault config.catppuccin.flavor);
          enabledExtensions = with spicePkgs.extensions; [
            adblock
            keyboardShortcut
          ];
        };
      };
  };
}
