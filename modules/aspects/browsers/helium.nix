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
  den.aspects.browser = {
    default.helium = asDefault;
    helium = {
      # TODO: Remove this input once nixpkgs packages Helium for both hosts.
      flake-file.inputs.helium = {
        url = "github:schembriaiden/helium-browser-nix-flake";
        inputs.nixpkgs.follows = "nixpkgs";
        inputs.utils.follows = "flake-utils";
      };

      homeManager =
        {
          config,
          lib,
          pkgs,
          ...
        }:
        let
          inherit (pkgs.stdenv.hostPlatform) isDarwin system;
          extensionIds = import ./_extensions.nix;
          extensionDir =
            if isDarwin then
              "Library/Application Support/net.imput.helium/External Extensions"
            else
              "${config.xdg.configHome}/net.imput.helium/External Extensions";
        in
        {
          home.packages = [ inputs.helium.packages.${system}.default ];
          home.file = lib.genAttrs (map (id: "${extensionDir}/${id}.json") extensionIds) (_: {
            text = builtins.toJSON {
              # Helium resolves this URL through its extension download service.
              external_update_url = "https://update-url-to-be-replaced.qjz9zk";
            };
          });
        };
    };
  };
}
