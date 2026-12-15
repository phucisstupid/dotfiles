{ den, inputs, ... }: {
  den.aspects.editor.default.lazyvim = {
    includes = [ den.aspects.editor.lazyvim ];
    homeManager.programs.neovim.defaultEditor = true;
  };

  den.aspects.editor.lazyvim = {
    flake-file.inputs.lazyvim-nix = {
      url = "github:pfassina/lazyvim-nix";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-utils.follows = "flake-utils";
      };
    };

    homeManager = {
      imports = [ inputs.lazyvim-nix.homeManagerModules.default ];

      programs.neovim.viAlias = true;

      programs.lazyvim = {
        enable = true;
        pluginSource = "nixpkgs";
        extras = {
          ai.copilot.enable = true;
          coding = {
            mini-surround.enable = true;
            yanky.enable = true;
          };
          lang = {
            nix.enable = true;
            python.enable = true;
            markdown.enable = true;
          };
          util.mini-hipatterns.enable = true;
        };
        plugins.colorscheme = ''
          return {
            "LazyVim/LazyVim",
            opts = {
              colorscheme = "catppuccin-nvim",
            },
          }
        '';
      };
    };
  };
}
