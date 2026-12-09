{ den, inputs, ... }:
let
  sharedExtensions = [
    "nngceckbapebfimnlniiiahkandclblb" # Bitwarden Password Manager
    "lnjaiaapbakfhlbjenjkhffcdpoompki" # Catppuccin Web File Icons
    "hlepfoohegkhhmjieoechaddaejaokhf" # Refined GitHub
    "mnjggcdmjocbbbhaepdhchncahnbgone" # SponsorBlock
    "clngdbkpkpeebahjckkjfobafhncgmne" # Stylus
    "dbepggeogbaibhgnhhndojpepiihcmeb" # Vimium
  ];

  chromiumDefault = {
    includes = [ den.aspects.browser.chromium ];
    homeManager =
      { config, lib, ... }:
      lib.mkIf config.programs.chromium.enable {
        home.sessionVariables.BROWSER = "chromium";
      };
  };
  heliumDefault = {
    includes = [ den.aspects.browser.helium ];
    homeManager.home.sessionVariables.BROWSER = "helium";
  };
in
{
  # TODO: Remove this input once nixpkgs packages Helium for both hosts.
  flake-file.inputs.helium = {
    url = "github:schembriaiden/helium-browser-nix-flake";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  den.aspects.browser = {
    default = {
      chromium = chromiumDefault;
      helium = heliumDefault;
    };

    chromium = {
      default = chromiumDefault;
      homeManager =
        { lib, pkgs, ... }:
        lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
          programs.chromium = {
            enable = true;
            extensions = [
              "ddkjiahejlhfcafbddmgiahcphecmpfh" # uBlock Origin Lite
            ]
            ++ sharedExtensions;
          };
        };
    };

    helium = {
      default = heliumDefault;
      homeManager =
        {
          config,
          lib,
          pkgs,
          ...
        }:
        let
          extensionDir =
            if pkgs.stdenv.hostPlatform.isDarwin then
              "Library/Application Support/net.imput.helium/External Extensions"
            else
              "${config.xdg.configHome}/net.imput.helium/External Extensions";
        in
        {
          home.packages = [ inputs.helium.packages.${pkgs.stdenv.hostPlatform.system}.default ];
          home.file = lib.genAttrs (map (id: "${extensionDir}/${id}.json") sharedExtensions) (_: {
            text = builtins.toJSON {
              # Helium resolves this URL through its extension download service.
              external_update_url = "https://update-url-to-be-replaced.qjz9zk";
            };
          });
        };
    };
  };
}
