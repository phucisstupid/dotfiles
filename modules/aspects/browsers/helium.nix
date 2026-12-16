{ den, inputs, ... }:
let
  asDefault = {
    includes = [ den.aspects.browser.helium ];
    homeManager =
      { lib, pkgs, ... }:
      {
        home.sessionVariables.BROWSER = "helium";
        xdg.mimeApps = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
          enable = lib.mkDefault true;
          defaultApplications = {
            "text/html" = "helium.desktop";
            "x-scheme-handler/http" = "helium.desktop";
            "x-scheme-handler/https" = "helium.desktop";
            "x-scheme-handler/about" = "helium.desktop";
            "x-scheme-handler/unknown" = "helium.desktop";
          };
        };
      };
  };
in
{
  # TODO: Remove this input once nixpkgs packages Helium for both hosts.
  flake-file.inputs.helium = {
    url = "github:schembriaiden/helium-browser-nix-flake";
    inputs = {
      nixpkgs.follows = "nixpkgs";
      utils.inputs.systems.follows = "systems";
    };
  };

  den.aspects.browser = {
    default.helium = asDefault;
    helium.homeManager =
      {
        lib,
        pkgs,
        ...
      }:
      let
        inherit (pkgs.stdenv.hostPlatform) isDarwin isLinux system;
        extensionIds = import ./_extensions.nix;
        mkExtensionFiles =
          dir:
          lib.genAttrs (map (id: "${dir}/${id}.json") extensionIds) (_: {
            text = builtins.toJSON {
              # Helium resolves this URL through its extension download service.
              external_update_url = "https://update-url-to-be-replaced.qjz9zk";
            };
          });
      in
      {
        home.packages = [ inputs.helium.packages.${system}.default ];
        home.file = lib.mkIf isDarwin (
          mkExtensionFiles "Library/Application Support/net.imput.helium/External Extensions"
        );
        xdg.configFile = lib.mkIf isLinux (mkExtensionFiles "net.imput.helium/External Extensions");
      };
  };
}
