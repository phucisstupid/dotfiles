{
  den,
  inputs,
  ...
}:
{
  flake-file.inputs.spicetify-nix = {
    url = "github:Gerg-L/spicetify-nix";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  den.aspects.app.spotify = {
    includes = [ (den.batteries.unfree [ "spotify" ]) ];

    homeManager =
      {
        config,
        lib,
        pkgs,
        user,
        ...
      }:
      let
        spicePkgs = inputs.spicetify-nix.legacyPackages.${pkgs.stdenv.hostPlatform.system};
        themed = user.hasAspect den.aspects.appearance.catppuccin && config.catppuccin.enable;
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
